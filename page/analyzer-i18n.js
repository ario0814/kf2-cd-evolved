/* Text of the spawn cycle analyzer (analyzer.html, dom.js) in every language.
   Zed, game length and difficulty names stay as the game writes them. */
(function (root, dict) {
  if (typeof module === 'object' && module.exports) module.exports = dict;
  else root.CDI18n.add(dict);
})(typeof self !== 'undefined' ? self : this, {
  en: {
    'az.title': 'Analyzer', 'az.cond': 'Conditions', 'az.cycle': 'Cycle', 'az.length': 'Length', 'az.diff': 'Difficulty',
    'az.analyze': 'Analyze',
    'az.hint': 'Changing the cycle, length, difficulty or WSF analyzes again right away. The counts use the same formula as KF2 (spawn order and timing are not covered).',
    'az.wave': 'Wave', 'az.waveNav': 'Choose a wave', 'az.empty': 'Pick the conditions and the waves appear here.', 'az.all': 'All',
    'az.byCat': 'By category', 'az.byGroup': 'By group', 'az.byZed': 'By zed',
    'az.colName': 'Name', 'az.colCount': 'Count', 'az.colShare': 'Share', 'az.colRaged': 'Spawn enraged',
    'az.trash': 'Trash', 'az.medium': 'Medium', 'az.large': 'Large', 'az.total': 'Total', 'az.albino': 'Albino', 'az.other': 'Other'
  },
  ja: {
    'az.title': 'アナライザー', 'az.cond': '条件', 'az.cycle': 'サイクル', 'az.length': '長さ', 'az.diff': '難易度',
    'az.analyze': '分析する',
    'az.hint': 'サイクル・長さ・難易度・WSF を変えると、すぐに分析し直します。体数は KF2 と同じ計算で出します（湧く順番やタイミングは扱いません）。',
    'az.wave': 'Wave', 'az.waveNav': 'Wave の切り替え', 'az.empty': '条件を選ぶと、ここに Wave が並びます。', 'az.all': '全体',
    'az.byCat': '分類別', 'az.byGroup': 'グループ別', 'az.byZed': 'Zed 別',
    'az.colName': '名前', 'az.colCount': '体数', 'az.colShare': '割合', 'az.colRaged': '湧いた時点で怒る',
    'az.trash': '雑魚', 'az.medium': '中型', 'az.large': '大型', 'az.total': '合計', 'az.albino': 'アルビノ', 'az.other': 'その他'
  },
  'zh-CN': {
    'az.title': '分析器', 'az.cond': '条件', 'az.cycle': '刷怪循环', 'az.length': '长度', 'az.diff': '难度',
    'az.analyze': '分析',
    'az.hint': '更改刷怪循环、长度、难度或 WSF 后会立即重新分析。数量按与 KF2 相同的公式计算（不涉及刷怪顺序和时机）。',
    'az.wave': 'Wave', 'az.waveNav': '选择 Wave', 'az.empty': '选择条件后，Wave 会显示在这里。', 'az.all': '全部',
    'az.byCat': '按类别', 'az.byGroup': '按组', 'az.byZed': '按 Zed',
    'az.colName': '名称', 'az.colCount': '数量', 'az.colShare': '占比', 'az.colRaged': '出生即狂暴',
    'az.trash': '杂兵', 'az.medium': '中型', 'az.large': '大型', 'az.total': '合计', 'az.albino': '白化', 'az.other': '其他'
  },
  'zh-TW': {
    'az.title': '分析器', 'az.cond': '條件', 'az.cycle': '刷怪循環', 'az.length': '長度', 'az.diff': '難度',
    'az.analyze': '分析',
    'az.hint': '變更刷怪循環、長度、難度或 WSF 後會立即重新分析。數量依與 KF2 相同的公式計算（不涉及刷怪順序與時機）。',
    'az.wave': 'Wave', 'az.waveNav': '選擇 Wave', 'az.empty': '選擇條件後，Wave 會顯示在這裡。', 'az.all': '全部',
    'az.byCat': '依類別', 'az.byGroup': '依群組', 'az.byZed': '依 Zed',
    'az.colName': '名稱', 'az.colCount': '數量', 'az.colShare': '占比', 'az.colRaged': '出生即狂暴',
    'az.trash': '雜兵', 'az.medium': '中型', 'az.large': '大型', 'az.total': '合計', 'az.albino': '白化', 'az.other': '其他'
  },
  ko: {
    'az.title': '분석기', 'az.cond': '조건', 'az.cycle': '사이클', 'az.length': '길이', 'az.diff': '난이도',
    'az.analyze': '분석',
    'az.hint': '사이클, 길이, 난이도, WSF를 바꾸면 바로 다시 분석합니다. 수는 KF2와 같은 공식으로 계산합니다(스폰 순서와 타이밍은 다루지 않습니다).',
    'az.wave': 'Wave', 'az.waveNav': 'Wave 선택', 'az.empty': '조건을 고르면 여기에 Wave가 나옵니다.', 'az.all': '전체',
    'az.byCat': '분류별', 'az.byGroup': '그룹별', 'az.byZed': 'Zed별',
    'az.colName': '이름', 'az.colCount': '수', 'az.colShare': '비율', 'az.colRaged': '스폰 시 분노',
    'az.trash': '잡몹', 'az.medium': '중형', 'az.large': '대형', 'az.total': '합계', 'az.albino': '알비노', 'az.other': '기타'
  },
  ru: {
    'az.title': 'Анализатор', 'az.cond': 'Условия', 'az.cycle': 'Цикл', 'az.length': 'Длина', 'az.diff': 'Сложность',
    'az.analyze': 'Анализ',
    'az.hint': 'При смене цикла, длины, сложности или WSF анализ сразу повторяется. Количество считается по той же формуле, что и в KF2 (порядок и время появления не учитываются).',
    'az.wave': 'Волна', 'az.waveNav': 'Выбор волны', 'az.empty': 'Выберите условия, и здесь появятся волны.', 'az.all': 'Все',
    'az.byCat': 'По категориям', 'az.byGroup': 'По группам', 'az.byZed': 'По зедам',
    'az.colName': 'Название', 'az.colCount': 'Кол-во', 'az.colShare': 'Доля', 'az.colRaged': 'В ярости при появлении',
    'az.trash': 'Мелкие', 'az.medium': 'Средние', 'az.large': 'Крупные', 'az.total': 'Всего', 'az.albino': 'Альбиносы', 'az.other': 'Прочие'
  }
});
