#!/usr/bin/env python3
"""Rebuild the server's records from the match files in KFGame/Stats.

  python3 tools/rebuild-records.py <KFGame/Stats> --out <new folder> [--ini <file> ...]

Reads every CDEvolved_Match-*.json and writes, to the new folder only:

  KFCDEvolvedMatches.ini   one line for every match (CD_MatchLog)
  KFCDEvolvedRecords.ini   the clears, the totals per map and cycle, the badges (CD_RecordStore)

--ini takes the ini files the server has or had, as many as there are:
KFCDEvolved.ini of an older version or a backup of it, KFCDEvolvedRecords.ini,
KFCDEvolvedMatches.ini. What only they know (ratings, badges, clears without a
match file) is added. Nothing is counted twice:

  - a match is one match, however many files or lists it is in (its time and map)
  - a clear from an ini and the match file it belongs to are one clear; the ini's is kept
  - for each map and cycle the larger number is taken, the match files' or an ini's, never their sum

No file that is read is changed. To use the result: stop the server, keep a
copy of its two ini files, put these in KFGame/Config, start the server. (A
running server writes its own over them.)

A clear made from a match file has the time the match ended, not the time of
the clear. Matches of a version before 0.9 have no ranking verdict: their
clears are listed under the older ranking rule, like the records of that time.
Match files before version 3 mark every victory without a boss as a cheat:
those stay off the ranking with the reason "unsure".
"""
import argparse
import datetime
import glob
import json
import os
import re
import sys

LAST_WAVE = (4, 7, 10)
# CD_Survival.SearchUniqueSettings: key in the settings code, default, name in the record, how it is written
OPTIONS = [
    ('aa', 'true', 'AlbinoAlphas', 'bool'), ('ac', 'true', 'AlbinoCrawlers', 'bool'), ('ag', 'true', 'AlbinoGorefasts', 'bool'),
    ('dr', 'true', 'DisableRobots', 'bool'), ('fprs', 'false', 'FleshpoundRageSpawns', 'bool'), ('swt', '1', 'StartingWeaponTier', 'text'),
    ('swfa', 'true', 'StartwithFullAmmo', 'bool'), ('swfar', 'false', 'StartwithFullArmor', 'bool'), ('swfg', 'true', 'StartwithFullGrenade', 'bool'),
    ('cs', '0', 'CohortSize', 'text'), ('wsf', '12', 'WaveSizeFakes', 'text'), ('sm', '0', 'SpawnMod', 'text'), ('sp', '1', 'SpawnPoll', 'text'),
    ('schpf', '6', 'ScrakeHPFakes', 'text'), ('fphpf', '6', 'FleshpoundHPFakes', 'text'), ('qphpf', '6', 'QuarterpoundHPFakes', 'text'),
    ('thpf', '6', 'TrashHPFakes', 'text'), ('ztc', 'true', 'ZedTeleportCloser', 'bool'),
]
# CD_Survival.CompetitiveExtras, in the order of AllSettings
EXTRAS = [
    ('boss', 'all', 'Boss'), ('bd', '0', 'BossDifficulty'), ('db', 'true', 'DisableBoss'), ('dbm', 'true', 'DisableBossMinions'),
    ('ds', 'true', 'DisableSpawners'), ('tt', '7', 'TraderTime'), ('ztsm', 'clockwork', 'ZTSpawnMode'),
    ('perks', 'commando,support,fieldmedic,gunslinger,sharpshooter,swat', 'AllowedPerks'), ('nzt', 'false', 'NoZedTime'),
    ('hso', 'false', 'HeadshotOnly'), ('zs', '1.0', 'ZedSpeed'), ('zd', '1.0', 'ZedDamage'), ('bc', '1', 'BossCount'), ('loop', 'false', 'LoopWaves'),
    ('ev', 'none', 'ExcludedVolumes'), ('vw', 'none', 'VolumeWeights'), ('zr', 'none', 'ZedReplace'), ('sw', 'none', 'SpecialWave'),
    ('fm', 'ignore_humans', 'FakesMode'), ('bhpf', '1', 'BossHPFakes'), ('ztss', '1.5', 'ZTSpawnSlowdown'),
]
# the lowest and highest value of the settings that can be a table (CD_DynamicSetting_*)
LIMITS = {'mm': (0, 10000), 'wsf': (1, 160), 'cs': (0, 10000), 'sp': (0.1, 60), 'sm': (0, 1),
          'schpf': (1, 32), 'fphpf': (1, 32), 'qphpf': (1, 32), 'thpf': (1, 32)}
STAGE_IGNORED = ('Boss', 'BossCount', 'DisableBoss', 'TraderTime', 'LoopWaves')
PERKS = {'Berserker': 'Zerk', 'Commando': 'Com', 'Support': 'Sup', 'FieldMedic': 'Med', 'Firebug': 'Bug', 'Demolitionist': 'Demo',
         'Gunslinger': 'GS', 'Sharpshooter': 'SS', 'Swat': 'Swat', 'SWAT': 'Swat', 'Survivalist': 'Surv'}


# ---------------------------------------------------------------- text, as CD_RecordStore.Enc / Dec

def enc(s):
    out = []
    for c in s.replace('%', '%25'):
        if 32 <= ord(c) <= 126:
            out.append(c)
        else:
            u = c.encode('utf-16-be')
            out.extend('%%u%04x' % int.from_bytes(u[i:i + 2], 'big') for i in range(0, len(u), 2))
    return ''.join(out).replace('"', '%22').replace('\\', '%5C')


def dec(s):
    s = re.sub(r'%u([0-9a-fA-F]{4})', lambda m: chr(int(m.group(1), 16)), s)
    s = s.encode('utf-16', 'surrogatepass').decode('utf-16', 'replace')
    return s.replace('%22', '"').replace('%5C', '\\').replace('%25', '%')


def plain(s):
    return str(s).replace('|', '/').replace('\r', ' ').replace('\n', ' ')


def number(s, default=0.0):
    m = re.match(r'\s*(-?\d+(?:\.\d+)?)', str(s))
    return float(m.group(1)) if m else default


def is_number(s):
    return re.match(r'^-?[\d.]+f?$', str(s)) is not None


def when(stamp):
    m = re.match(r'(\d{4})/(\d\d)/(\d\d)\D+(\d\d):(\d\d):(\d\d)', stamp or '')
    return datetime.datetime(*map(int, m.groups())) if m else None


# ---------------------------------------------------------------- ini files

def read_ini(path):
    """{section in lower case: [(key in lower case, value)]}"""
    raw = open(path, 'rb').read()
    if raw[:2] == b'\xff\xfe':
        text = raw.decode('utf-16')
    elif raw[:3] == b'\xef\xbb\xbf':
        text = raw.decode('utf-8-sig')
    else:
        try:
            text = raw.decode('utf-8')
        except UnicodeDecodeError:
            text = raw.decode('latin-1')
    out, cur = {}, None
    for line in text.splitlines():
        if line.startswith('[') and line.rstrip().endswith(']'):
            cur = out.setdefault(line.strip()[1:-1].lower(), [])
        elif cur is not None and '=' in line and not line.startswith(';'):
            k, v = line.split('=', 1)
            cur.append((re.sub(r'\[\d+\]$', '', k.strip()).lower(), v))
    return out


def values(ini, section, key):
    out = [v for k, v in ini.get(section.lower(), []) if k == key.lower()]
    return [v[1:-1] if len(v) > 1 and v[0] == v[-1] == '"' else v for v in out]


def struct(text):
    """(Map="KF-X",Len=0,...) -> {'map': 'KF-X', 'len': '0'}"""
    return {k.lower(): (q if q is not None and v == '' else v) or q or ''
            for k, q, v in ((m.group(1), m.group(2), m.group(3) or '') for m in re.finditer(r'(\w+)=(?:"([^"]*)"|([^,()]*))', text))}


# ---------------------------------------------------------------- match files

def load_match(path):
    text = open(path, encoding='utf-8-sig', errors='replace').read()
    try:
        return json.loads(text, strict=False)
    except ValueError:
        # the first versions cut lines at about 1,000 characters, in the middle of a string or a word
        return json.loads(re.sub(r'\r?\n(?! *["\]{}\[])', '', text), strict=False)


def settings_of(j):
    out, last = {}, ''
    for p in str(j.get('settingsCode') or '').split('/')[1:]:
        if '=' in p:
            last, v = p.split('=', 1)
            out[last] = v
        elif p and out.get(last, '')[:6].lower() == 'table;':
            out[last] += '/' + p  # the next row of a table
    return out


def setting(code, key, default, wave):
    """A setting as a number, in that wave (an entry of teamWaves). A table gives the wave's row and the players'
    column, the last ones repeat (CD_ValueProgram_IniDefs). The other formulas are only known to the server
    ('ini', 'bilinear;...'): the wave's own MaxMonsters, or the default."""
    text = str(code.get(key, default))
    if text[:6].lower() == 'table;':
        rows = [r for r in text[6:].split('/') if r]
        if rows:
            cols = rows[min(max(int(wave.get('wave') or 1) - 1, 0), len(rows) - 1)].split(',')
            text = cols[min(max(int(wave.get('players') or 1) - 1, 0), len(cols) - 1)]
    elif not is_number(text):
        text = wave.get('maxMonsters') or 0 if key == 'mm' else default
    v = number(text, number(default))
    low, high = LIMITS.get(key, (v, v))
    v = min(max(v, low), high)
    return v if key in ('sp', 'sm') else int(v + 0.5)


def same(a, b):
    a, b = str(a), str(b)
    return a.lower() == b.lower() or (is_number(a) and is_number(b) and number(a) == number(b))


def options_text(code, length, wave):
    s = '?' + ('GameLength=%d?' % length if length != 2 else '')
    for key, default, name, kind in OPTIONS:
        v = code.get(key, '0' if key == 'cs' else default)
        # the number decides if it is named, its text is written (CD_Survival.SearchUniqueSettings)
        if not same(setting(code, key, default, wave) if key in LIMITS else v, default):
            s += '%s=%s?' % (name, v.capitalize() if kind == 'bool' else v)
    return s


def extras_text(code, stages):
    out = []
    for key, default, name in EXTRAS:
        v = code.get(key, default)
        if same(v, default) or (stages and name in STAGE_IGNORED):
            continue
        out.append('%s:%s' % (name, v.replace('|', '/').replace(' ', '_').replace(';', ',').replace('?', '')))
    return ';'.join(out)


# KF2's own MaxMonsters by difficulty for 1, 2 and more players (KFAISpawnManager), what MaxMonsters=0 gives
KF2_MM = [(10, 14, 32), (11, 18, 32), (12, 18, 32), (12, 18, 32)]


def mm_of(code, wave, difficulty):
    """CD_Survival.NumberOfMM"""
    mm = setting(code, 'mm', 0, wave)
    if mm > 0:
        return mm
    return KF2_MM[min(max(difficulty, 0), 3)][min(max(int(wave.get('players') or 1), 1), 3) - 1]


def low_hpf(code, wave):
    """CD_Survival.LowHPFakes: the large zeds' HP fakes when below the usual 6, else ''"""
    low = min(setting(code, k, 6, wave) for k in ('schpf', 'fphpf', 'qphpf'))
    return low if low < 6 else ''


def perk_of(p):
    perk = (p.get('contribution') or {}).get('perk') or (p.get('perkDetail') or {}).get('perk') or ''
    if not perk:
        perk = next((w.get('perk') for w in p.get('contribWaves') or [] if w.get('perk')), '')
    return str(perk).replace('KFPerk_', '').replace('None', '')


def account(steam_id):
    """CD_Survival.ConvertID: the low 32 bits, signed like the game's int. The ID is "0x0110..." or decimal."""
    try:
        v = int(str(steam_id), 0) & 0xFFFFFFFF
    except ValueError:
        return '0'
    return str(v - (1 << 32) if v >= 1 << 31 else v)


class Match:
    def __init__(self, j, path):
        self.j, self.path = j, path
        self.time, self.map = str(j['time']), plain(j.get('map', ''))
        self.end = when(self.time)
        if self.end is None:
            raise ValueError('no time')
        self.cycle, self.length = plain(j.get('cycle', '')), int(j.get('gameLength', 0))
        self.code = settings_of(j)
        self.waves = j.get('teamWaves') or []
        self.players = j.get('players') or []
        self.ranking = j.get('ranking') or {}
        # "cond" was a reason while development versions had record conditions
        self.reasons = [str(r) for r in self.ranking.get('reasons') or [] if r != 'cond']
        # before version 3 every victory without a boss had the reason "cheat": it cannot be told from a real one
        if int(number(j.get('version', 0))) < 3 and j.get('victory') and self.code_true('db') and j.get('templateId') != 'bossrush':
            self.reasons = ['unsure' if r == 'cheat' else r for r in self.reasons]
        self.board = str(self.ranking.get('board') or '')
        self.template = str(j.get('templateId') or '')
        self.stages = self.template == 'bossrush'
        # in the server when the match ended. Since 0.12.1 a player who left keeps the totals and has "left";
        # before, only the players still there had totals (they are read from the controller)
        self.present = [p for p in self.players if isinstance(p.get('totals'), dict) and not p.get('left')]
        self.victory = bool(j.get('victory'))
        # everyone had left
        self.abandoned = not self.victory and bool(self.players) and not self.present
        last = self.waves[-1] if self.waves else {}
        self.mm, self.wsf = mm_of(self.code, last, int(j.get('difficulty', 0))), setting(self.code, 'wsf', 12, last)
        self.clear = self.find_clear()

    def code_true(self, key):
        """A setting that is on unless the settings code says otherwise"""
        return self.code.get(key, 'true').lower() != 'false'

    def find_clear(self):
        """The index of the wave that made the run a clear (CD_Survival.WaveEnded), or None"""
        if self.stages:
            return len(self.waves) - 1 if self.victory and self.waves else None
        last = LAST_WAVE[self.length] if 0 <= self.length < 3 else 10
        for i, w in enumerate(self.waves):
            if w.get('wave') == last and (w.get('loop') or 1) == 1 and not w.get('boss') and w.get('result') in ('cleared', 'won'):
                return i
        return None

    def people(self):
        """CD_MatchLog.TeamText: one entry for every Steam ID, the stays of a player who left and came back
        added up, those in the server at the end first. An entry: [id, perk, the nine totals, name, here]"""
        keys = ('kills', 'deaths', 'damageDealt', 'damageTaken', 'healsGiven', 'largeKills', 'shotsFired', 'shotsHit', 'headshots')
        out, by_id = [], {}
        for p in self.players:
            t = p.get('totals')
            if not isinstance(t, dict):
                # a file of before 0.12.1: what the waves closed while the player was there add up to
                t = {k: sum(int(w.get(k) or 0) for w in p.get('waves') or []) for k in keys[:6]}
            nums = [int(t.get(k) or 0) for k in keys]
            here = any(p is q for q in self.present)
            sid = plain(p.get('steamId', '')).replace(',', '')
            e = by_id.get(sid) if sid else None
            if e is None:
                e = [sid, perk_of(p), nums, plain(p.get('name', '')), here]
                out.append(e)
                if sid:
                    by_id[sid] = e
                continue
            e[2] = [a + b for a, b in zip(e[2], nums)]
            if perk_of(p) and (here or not e[4] or not e[1]):
                e[1] = perk_of(p)
            if here or not e[4]:
                e[3] = plain(p.get('name', ''))
            e[4] = e[4] or here
        return [e for e in out if e[4]] + [e for e in out if not e[4]]

    def line(self):
        """CD_MatchLog.Add"""
        people = self.people()
        ch = self.j.get('challenge') or {}
        why = list(self.reasons)
        f = ['2', self.time, self.map, self.cycle, 'W' if self.victory else 'A' if self.abandoned else 'L',
             int(self.j.get('waveReached', 0)), (LAST_WAVE[self.length] if 0 <= self.length < 3 else 10) + 1, self.length,
             int(self.j.get('difficulty', 0)), self.mm, self.wsf,
             round(sum(float(w.get('duration') or 0) for w in self.waves)), sum(1 for e in people if e[4]), sum(int(w.get('deaths') or 0) for w in self.waves),
             self.board, ','.join(why), ch.get('score', -1) if ch else -1, ch.get('tier', '') if ch else '', low_hpf(self.code, self.waves[-1] if self.waves else {})]
        for e in people:
            f.append(','.join([e[0], e[1]] + [str(n) for n in e[2]] + [e[3]]))
        return enc('|'.join(str(x) for x in f))

    def record(self):
        """CD_Survival.CDRecord and CD_Leaderboard.BuildMeta, for the wave that made it a clear"""
        run = self.waves[:self.clear + 1]
        retries = sum(1 for w in run if w.get('result') == 'wiped')
        secs = sum(float(w.get('duration') or 0) for w in run if w.get('result') != 'wiped')
        deaths = sum(int(w.get('deaths') or 0) for w in run)
        ch = self.j.get('challenge') or {}
        why = [r for r in self.reasons if r != 'retry' or retries > 0]
        extras = extras_text(self.code, self.stages)
        dyn = self.j.get('dynamicDifficulty') or {}
        meta = '#cde2 d=%d l=%d w=%d c=%d mm=%d p=%d t=%.1f r=%d x=%d s=%s' % (
            int(self.j.get('difficulty', 0)), self.length, setting(self.code, 'wsf', 12, run[-1]), setting(self.code, 'cs', 0, run[-1]), mm_of(self.code, run[-1], int(self.j.get('difficulty', 0))),
            int(run[-1].get('players') or len(self.present)), secs, retries, deaths, ch.get('score', -1) if ch else -1)
        meta += ' k=%s' % ch['tier'] if ch and ch.get('tier') else ''
        mode = str(dyn.get('mode') or 'classic').lower()
        meta += ' m=%s' % mode if mode != 'classic' else ''
        if self.ranking.get('rule'):
            meta += ' rk=%d' % int(self.ranking['rule'])
        meta += ' q=%s' % ','.join(why) if why else ''
        meta += ' u=%s' % extras if extras else ''
        meta += ' b=%s' % self.board if self.board else ''
        team = ''.join('%s : %s : %s|' % (account(p.get('steamId', '')), PERKS.get(perk_of(p), 'unknown'), plain(p.get('name', '')))
                       for p in self.present or self.players)
        cycle = self.template if self.stages else self.cycle
        return '%s|%s|%s|%s|%s|%s%s|' % (self.time, self.map, cycle, plain(self.code.get('mm', self.mm)), options_text(self.code, self.length, run[-1]), team, meta)


# ---------------------------------------------------------------- totals

def totals_of(matches):
    maps, cycles, mwipes, cwipes = {}, {}, {}, {}
    for m in matches:
        if m.stages:
            continue
        if 'practice' not in m.reasons and not m.abandoned:
            for w in m.waves:
                if w.get('result') == 'wiped' and int(w.get('wave') or 0) > 0:
                    for d, n in ((mwipes, m.map), (cwipes, m.cycle)):
                        k = (n.lower(), m.length, int(w['wave']))
                        d.setdefault(k, [n, 0])[1] += 1
        n = len(m.present)
        if m.abandoned or n == 0 or m.j.get('winMatch'): # ended with WinMatch: neither won nor lost
            continue
        deaths = sum(int(p['totals'].get('deaths') or 0) for p in m.present)
        r = maps.setdefault((m.map.lower(), m.length), dict(name=m.map, matches=0, wins=0, wavesum=0, deaths=0, last=''))
        r['matches'] += 1
        r['wins'] += m.victory
        r['wavesum'] += int(m.j.get('waveReached', 0))
        r['deaths'] += deaths
        r['last'] = max(r['last'], m.time[:10])
        if m.cycle.lower() in ('', 'ini', 'unmodded'):
            continue
        r = cycles.setdefault((m.cycle.lower(), m.length), dict(name=m.cycle.lower(), matches=0, wins=0, deaths=0, playermatches=0, ratingsum=0, ratingcount=0))
        r['matches'] += 1
        r['wins'] += m.victory
        r['deaths'] += deaths
        r['playermatches'] += n
    return maps, cycles, mwipes, cwipes


def take_larger(ours, rows, name, fields):
    """The row with more matches wins as a whole (its wins and deaths belong to it); ratings on their own"""
    for text in rows:
        s = struct(text)
        key = (s.get(name, '').lower(), int(number(s.get('len', 0))))
        if not key[0] or int(number(s.get('gen', 0))):
            continue
        r = {f: int(number(s.get(f, 0))) for f in fields}
        r['name'] = s[name]
        if 'last' in s:
            r['last'] = s['last']
        cur = ours.get(key)
        if cur is None:
            ours[key] = dict({'last': ''}, **r) if name == 'map' else r
            continue
        rating = max((cur.get('ratingcount', 0), cur.get('ratingsum', 0)), (r.get('ratingcount', 0), r.get('ratingsum', 0)))
        last = max(cur.get('last', ''), r.get('last', ''))
        if r['matches'] > cur['matches']:
            cur.update(r)
        if name == 'cycle':
            cur['ratingcount'], cur['ratingsum'] = rating
        else:
            cur['last'] = last


def take_larger_wipes(ours, rows, name):
    for text in rows:
        s = struct(text)
        key = (s.get(name, '').lower(), int(number(s.get('len', 0))), int(number(s.get('wave', 0))))
        if key[0] and not int(number(s.get('gen', 0))):
            r = ours.setdefault(key, [s[name], 0])
            r[1] = max(r[1], int(number(s.get('wipes', 0))))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument('stats', help='the folder with CDEvolved_Match-*.json (KFGame/Stats)')
    ap.add_argument('--out', required=True, help='a new or empty folder for the result')
    ap.add_argument('--ini', action='append', default=[], help='an ini file the server has or had; can be given more than once')
    a = ap.parse_args()
    if not os.path.isdir(a.stats):
        sys.exit('No such folder: ' + a.stats)
    if os.path.isdir(a.out) and os.listdir(a.out):
        sys.exit('The folder for the result is not empty: ' + a.out)

    inis = [read_ini(p) for p in a.ini]
    for p, ini in zip(a.ini, inis):
        if values(ini, 'CDEvolved.CD_RecordStore', 'Marks'):
            sys.exit(p + ' has a reset of the records. Take it back on the server first (!cdresetrecords <kind> undo),\n'
                     'rebuild, and reset again: this tool cannot tell which matches the reset hid.')

    matches, seen, bad = [], set(), []
    for path in sorted(glob.glob(os.path.join(a.stats, 'CDEvolved_Match-*.json'))):
        try:
            m = Match(load_match(path), path)
            m.line()
        except Exception as e:  # one broken file must not stop the rest
            bad.append('%s (%s: %s)' % (os.path.basename(path), type(e).__name__, e))
            continue
        if (m.time, m.map.lower()) not in seen:
            seen.add((m.time, m.map.lower()))
            matches.append(m)
    matches.sort(key=lambda m: m.time)

    # every match, and those an ini lists without a file
    lines = {(m.time, m.map.lower()): m.line() for m in matches}
    listed = 0
    for ini in inis:
        for v in values(ini, 'CDEvolved.CD_MatchLog', 'M'):
            f = dec(v).split('|')
            if len(f) >= 19 and (f[1], f[2].lower()) not in lines:
                lines[(f[1], f[2].lower())] = v
                listed += 1

    # the clears: an ini's own records first, then the match files that have none
    clears = []
    for ini in inis:
        for v in values(ini, 'CDEvolved.CD_Recorder', 'CDRecords') + [dec(x) for x in values(ini, 'CDEvolved.CD_RecordStore', 'Clears')]:
            if v.count('|') >= 4 and v not in clears:
                clears.append(v)
    kept = len(clears)
    free = {}
    for i, c in enumerate(clears):
        f = c.split('|')
        if when(f[0]):
            free.setdefault((f[1].lower(), f[2].lower()), []).append((when(f[0]), i))
    made = 0
    for m in matches:
        if m.clear is None:
            continue
        # the ini's record of this match: made between its start and its end; the nearest one, used once
        length = sum(float(w.get('duration') or 0) + float(w.get('traderBefore') or 0) for w in m.waves[m.clear + 1:]) + 600
        have = free.get((m.map.lower(), (m.template if m.stages else m.cycle).lower()), [])
        near = [x for x in have if 0 <= (m.end - x[0]).total_seconds() <= length]
        if near:
            have.remove(max(near))
            continue
        clears.append(m.record())
        made += 1
    clears.sort(key=lambda c: c.split('|')[0])

    maps, cycles, mwipes, cwipes = totals_of(matches)
    badges, progressive = {}, []
    for ini in inis:
        old, new = 'CDEvolved.', 'CDEvolved.CD_RecordStore'
        take_larger(maps, values(ini, old + 'CD_MapStats', 'Stats') + values(ini, new, 'MapTotals'), 'map', ('matches', 'wins', 'wavesum', 'deaths'))
        take_larger(cycles, values(ini, old + 'CD_CycleStats', 'Stats') + values(ini, new, 'CycleTotals'), 'cycle',
                    ('matches', 'wins', 'deaths', 'playermatches', 'ratingsum', 'ratingcount'))
        take_larger_wipes(mwipes, values(ini, old + 'CD_MapStats', 'Wipes') + values(ini, new, 'MapWipes'), 'map')
        take_larger_wipes(cwipes, values(ini, old + 'CD_CycleStats', 'WaveWipes') + values(ini, new, 'CycleWipes'), 'cycle')
        for sec, key, is_enc in ((old + 'CD_Badges', 'BadgeTotals', False), (new, 'Badges', True)):
            for v in values(ini, sec, key):
                s = struct(v)
                n = [int(number(x)) for x in s.get('counts', '').split(',')]
                cur = badges.setdefault(s.get('id', ''), [s.get('name', '') if is_enc else enc(s.get('name', '')), n])
                size = max(len(n), len(cur[1]))
                cur[1] = [max(x) for x in zip(n + [0] * (size - len(n)), cur[1] + [0] * (size - len(cur[1])))]
        for v in values(ini, old + 'CD_DifficultyController', 'ProgressiveRecords') + [dec(x) for x in values(ini, new, 'Progressive')]:
            if v not in progressive:
                progressive.append(v)
    progressive.sort(key=lambda v: v.split('|')[0])

    os.makedirs(a.out, exist_ok=True)
    out = ['[CDEvolved.CD_MatchLog]'] + ['M=' + lines[k] for k in sorted(lines)] + ['bIndexed=False', '']
    write(os.path.join(a.out, 'KFCDEvolvedMatches.ini'), out)
    out = ['[CDEvolved.CD_RecordStore]', 'DataVer=1'] + ['Clears=' + enc(c) for c in clears]
    out += ['MapTotals=(Map="%s",Len=%d,Matches=%d,Wins=%d,WaveSum=%d,Deaths=%d,Last="%s",Gen=0)' % (
        r['name'], k[1], r['matches'], r['wins'], r['wavesum'], r['deaths'], r['last']) for k, r in sorted(maps.items())]
    out += ['MapWipes=(Map="%s",Len=%d,Wave=%d,Wipes=%d,Gen=0)' % (r[0], k[1], k[2], r[1]) for k, r in sorted(mwipes.items())]
    out += ['CycleTotals=(Cycle="%s",Len=%d,Matches=%d,Wins=%d,Deaths=%d,PlayerMatches=%d,RatingSum=%d,RatingCount=%d,Gen=0)' % (
        r['name'], k[1], r['matches'], r['wins'], r['deaths'], r['playermatches'], r['ratingsum'], r['ratingcount']) for k, r in sorted(cycles.items())]
    out += ['CycleWipes=(Cycle="%s",Len=%d,Wave=%d,Wipes=%d,Gen=0)' % (r[0], k[1], k[2], r[1]) for k, r in sorted(cwipes.items())]
    out += ['Badges=(ID="%s",Name="%s",Counts="%s")' % (k, r[0], ','.join(map(str, r[1]))) for k, r in badges.items() if k]
    out += ['Progressive=' + enc(v) for v in progressive] + ['']
    write(os.path.join(a.out, 'KFCDEvolvedRecords.ini'), out)

    print('Match files read: %d%s' % (len(matches), ', and %d matches only an ini lists' % listed if listed else ''))
    print('Clears: %d (%d from the ini files, %d made from match files)' % (len(clears), kept, made))
    print('Totals: %d maps, %d cycles; badges of %d players; %d progressive runs' % (len(maps), len(cycles), len(badges), len(progressive)))
    for b in bad:
        print('Could not be read: ' + b)
    print('Written to ' + os.path.abspath(a.out))


def write(path, lines):
    with open(path, 'w', encoding='ascii', newline='\r\n') as f:
        f.write('\n'.join(lines))


if __name__ == '__main__':
    main()
