// Reuse the same generated data and translations as page/commands.html.
const fs = require('node:fs');
const data = require('../page/commands/data.js');
const text = require('../page/commands/i18n.js');
const cycles = Object.entries(require('../cycles/catalog.json').cycles)
  .filter(([, c]) => c.inMod).map(([name]) => name).sort();
const groups = {info:'情報', server:'操作', client:'操作', fun:'練習', settings:'設定'};
const settingGroups = {spawn:'スポーン', health:'HP', zeds:'Zed', boss:'ボス', players:'プレイヤー', other:'その他'};
// Open to everyone, but the server refuses some of the arguments without admin rights.
const conditional = ['cdfeature','cdrules','cdhold','cdmuc','cdaoc','cdtemplate','cdschedule'];
for (const id of conditional)
  if (!data.commands.some(c => c.id === id)) throw Error('Unknown conditional command: ' + id);
for (const c of data.commands)
  if (c.auth < data.adminLevel && /\ban admin\b|\(admin\)/i.test(c.desc) && !conditional.includes(c.id))
    throw Error('Admin-only arguments, add to conditional: ' + c.id);
// Words in the parameter list that stand for a value the player types.
const placeholders = ['int','float','string','player','name_of_spawn_cycle','waveX','wsfX','zeds','profile','template'];
const list = [...data.commands, ...data.settings].map(c => {
  const setting = data.settingText.ja[c.option];
  const [summary, help] = text.CMD.ja[c.id] ?? [setting?.name, setting?.help];
  if (!summary || !help) throw Error('Translation missing: ' + c.id);
  const names = setting ? [...c.names].sort((a,b) => a.length - b.length) : c.names;
  const hints = setting ? [c.values] : c.params;
  const choices = hints.map(h => {
    if (h === 'bool') return ['true','false'];
    if (h === '1-5') return ['1','2','3','4','5'];
    if (h === '1~4') return ['1','2','3','4'];
    if (/^\d+-\d+$/.test(h)) return [];
    // "wave" is a real word everywhere but in !cdpractice, where it is the wave number.
    return h.split('|').filter(v => /^[A-Za-z0-9_.+-]+$/.test(v) && !v.endsWith('...') &&
      !placeholders.includes(v) && !(v === 'wave' && c.id === 'cdpractice'));
  });
  if (['cdsc','cdscore','cdsca'].includes(c.id))
    choices[0] = [...(c.id === 'cdsc' ? ['tier:S','tier:A','tier:B','tier:C','tier:D','unmodded'] : []),'ini', ...cycles];
  const examples = setting ? [text.SETTING_EXAMPLES[c.option]] :
    (text.EXAMPLES[c.id] || []).map(x => x.split(' ').slice(1).join(' '));
  return { id:c.id, names, summary, help, hints, choices,
    examples: examples.filter(v => v && !v.includes('<') && !choices[0]?.includes(v) && c.id !== 'cdreport'),
    category: c.id === 'cdpractice' ? '練習' : groups[c.cat], group:settingGroups[c.group] || '',
    admin:c.auth >= data.adminLevel, conditional:conditional.includes(c.id),
    share:c.view === 1 || c.view === 2 };
});
const cdConsole = [
  ['ImAdmin','CD と KF2 の管理者権限を同期','','KF2 管理者で実行すると、自分の Steam ID が CD の権限 Lv.4 として保存されます。登録済みの CD 管理者なら KF2 の管理者状態を有効にします。'],
  ['AdminMenu','CD 管理者メニューを開く','','CD の管理者メニューを開きます。チャットでは !cdam も使えます。'],
  ['CheckAuthList','権限リストを表示','','登録されているユーザー名をコンソールに出力します。'],
  ['AddAuthorityInfo','プレイヤーの権限を保存','STEAM_0:X:番号  レベル  [名前]','対象の Steam ID と権限レベル（0〜4）を指定します。Lv.4 は管理者です。既存の登録は上書きされます。'],
  ['ShowPathNodesNum','パスノード番号の表示切替','','マップ上のパスノード番号を表示・非表示にします。'],
  ['CheckCustomStart','開始位置の一覧','','登録済みのカスタム開始位置を確認します。'],
  ['AddCustomStart','開始位置を追加','ノード番号','指定したノードにプレイヤーの開始位置を追加します。'],
  ['RemoveCustomStart','開始位置を削除','番号','指定した開始位置を削除します。先に CheckCustomStart で登録内容を確認してください。'],
  ['ClearCustomStart','開始位置をすべて解除','','カスタム開始位置をすべて解除します。対象マップを確認してください。'],
  ['SetExtraCommand','応答コマンドを登録','キー  応答文','サーバーに !cdキー への応答を追加して保存します。']
];
const kfConsole = [
  ['AdminLogin','KF2 管理者ログイン','','パスワードはゲーム側で追記してください。KF2 のコンソール履歴に残る場合があります。'],
  ['AdminLogout','KF2 管理者ログアウト','','サーバー管理者からログアウトします。'],
  ['Kick','プレイヤーを退出させる','プレイヤー名','対象を確認してからゲーム側で確定してください。'],
  ['KickBan','プレイヤーを退出・BAN','プレイヤー名','対象の再参加を禁止します。ゲーム側で名前を慎重に確認してください。'],
  ['Admin','サーバーコマンドを実行','サーバーコマンド','サーバー側で実行する命令を入力します。パスワードなどの秘密情報は入力しないでください。'],
  ['Admin SetWave','Wave を指定','Wave 番号','現在の Zed を一掃し、指定した Wave に変更します。試合記録に残ります。'],
  ['Admin EndCurrentWave','現在の Wave を終了','','残りの Zed を一掃して Wave をクリアします。試合記録に残ります。'],
  ['Admin WinMatch','試合を勝利で終了','','現在の試合を強制的に勝利で終了します。試合記録に残ります。'],
  ['Admin SolePerksSystem','SolePerksSystem の切り替え','true|false','サーバーの SolePerksSystem の有効・無効を変更し、設定を保存します。']
];
for (const [category, rows] of [['CD 管理',cdConsole],['KF2',kfConsole]])
  for (const [name,summary,hint,help] of rows)
    list.push({id:name,names:[name],category,group:'',summary,help,hints:hint?[hint]:[],
      choices:hint.includes('|')?[hint.split('|')]:[],examples:[],admin:true,console:true});
if (new Set(list.flatMap(c => c.names.map(n => n.toLowerCase()))).size !== list.flatMap(c=>c.names).length)
  throw Error('Duplicate command');
fs.writeFileSync(process.argv[2], JSON.stringify(list));

// Use the web analyzer's supported-length mapping, scoring and overrides.
const scoring = require('../page/tierlist/scoring.js');
const source = require('../page/tierlist/data/cycles.json').cycles;
const overrides = require('../page/tierlist/overrides.json').cycles;
const rows = [];
for (const [name, {defs, inCatalog}] of Object.entries(source)) {
  for (const gameLength of ['long', 'medium', 'short']) {
    if (!scoring.defsForLength(defs, gameLength)) continue;
    const result = scoring.evaluate(name, defs, { ...scoring.CONFIG.baseline, gameLength }, overrides[name]);
    const {large, sc, fp, qpCount, waves} = result.metrics;
    if (large !== sc + fp + qpCount) throw Error('Unexpected large count: ' + name);
    rows.push({name, inCatalog, tier:result.tier, score:result.score, large, sc, fp, qp:qpCount, waves:waves.map(w=>w.large)});
  }
}
fs.writeFileSync(require('node:path').join(require('node:path').dirname(process.argv[2]),'cycles.json'), JSON.stringify(rows));
console.log('Cycles: %d variants',rows.length);
console.log('CD Overlay: %d commands, %d settings, %d console entries', data.commands.length, data.settings.length, list.length-data.commands.length-data.settings.length);
