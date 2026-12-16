/* CD Evolved translation review page (l10n.html) - its own text in every page
   language. English is the source; Korean, Traditional Chinese and Russian are
   machine-assisted drafts like the rest of the mod's text in those languages. */
(function (root, factory) {
  const api = factory();
  if (typeof module === 'object' && module.exports) module.exports = api;
  else { root.CDLocReviewText = api; if (root.CDI18n) root.CDI18n.add(api.dict); }
})(typeof self !== 'undefined' ? self : this, function () {
  'use strict';
  // the translation languages of the mod (Localization folders) by their own name
  const NAMES = {
    CHN: '简体中文', CHT: '繁體中文', JPN: '日本語', KOR: '한국어', PTB: 'Português (Brasil)', RUS: 'Русский', THA: 'ไทย'
  };
  // the language to review first for each page language
  const PREFERRED = { ja: 'JPN', 'zh-CN': 'CHN', 'zh-TW': 'CHT', ko: 'KOR', ru: 'RUS' };

  const dict = {
    en: {
      'lr.title': 'Translation review',
      'lr.intro': 'Many translations of the mod are AI drafts. Compare each one with the English, fix it if needed and mark it reviewed. Save downloads a file with your changes; the maintainer applies it with node tools/loc-review.js import.',
      'lr.lang': 'Language', 'lr.pkg': 'Package', 'lr.pkgAll': 'All packages', 'lr.sec': 'Section', 'lr.secAll': 'All sections',
      'lr.search': 'Search keys and text', 'lr.stateLabel': 'Show',
      'lr.state.todo': 'To review', 'lr.state.draft': 'Draft', 'lr.state.stale': 'Stale', 'lr.state.reviewed': 'Reviewed',
      'lr.state.missing': 'Missing', 'lr.state.edited': 'Edited', 'lr.state.all': 'All',
      'lr.tip.draft': 'Not reviewed yet', 'lr.tip.stale': 'Reviewed before, but the English or the translation changed since',
      'lr.tip.reviewed': 'Reviewed by a native speaker', 'lr.tip.missing': 'No translation: the game shows the English',
      'lr.col.key': 'Key', 'lr.col.int': 'English (INT)', 'lr.col.tr': 'Translation', 'lr.col.state': 'State',
      'lr.mark': 'Mark reviewed', 'lr.unmark': 'Undo review', 'lr.revert': 'Revert',
      'lr.save': 'Save ({n})', 'lr.discard': 'Discard edits', 'lr.discardAsk': 'Discard all {n} unsaved changes for {lang}?',
      'lr.count': '{n} of {total} texts', 'lr.progress': '{reviewed} of {total} reviewed ({pct}%)',
      'lr.more': 'Show {n} more', 'lr.none': 'No text matches.',
      'lr.ph': 'Markers', 'lr.ph.missing': 'Missing from the translation: {list}', 'lr.ph.extra': 'Not in the English: {list}',
      'lr.pb.empty': 'The text is empty.', 'lr.pb.newline': 'A line break cannot be saved: keep the text on one line (use the markers of the English).',
      'lr.pb.quote': 'Write a quotation mark as \\" inside the text.', 'lr.refused': 'The import will refuse this text until it is fixed.',
      'lr.saved': 'Saved {file}. Send it to the maintainer, or apply it: node tools/loc-review.js import {file}',
      'lr.nothing': 'Nothing to save yet.', 'lr.kept': 'Your changes are kept in this browser until you save or discard them.',
      'lr.keys': 'Ctrl+Enter in a translation marks it reviewed and moves to the next one.',
      'lr.noData': 'No data: run  node tools/loc-review.js export  first.',
      'lr.same': 'same as English'
    },
    ja: {
      'lr.title': '翻訳レビュー',
      'lr.intro': 'Modの翻訳の多くはAIによる下書きです。英語と見比べ、必要なら直してレビュー済みにしてください。「保存」で変更をファイルとしてダウンロードし、管理者が node tools/loc-review.js import で取り込みます。',
      'lr.lang': '言語', 'lr.pkg': 'パッケージ', 'lr.pkgAll': 'すべてのパッケージ', 'lr.sec': 'セクション', 'lr.secAll': 'すべてのセクション',
      'lr.search': 'キーと文を検索', 'lr.stateLabel': '表示',
      'lr.state.todo': '要レビュー', 'lr.state.draft': '下書き', 'lr.state.stale': '要再確認', 'lr.state.reviewed': 'レビュー済み',
      'lr.state.missing': '未翻訳', 'lr.state.edited': '編集中', 'lr.state.all': 'すべて',
      'lr.tip.draft': 'まだレビューされていません', 'lr.tip.stale': 'レビュー後に英語か訳文が変わりました',
      'lr.tip.reviewed': 'ネイティブがレビュー済み', 'lr.tip.missing': '訳がありません（ゲームでは英語が出ます）',
      'lr.col.key': 'キー', 'lr.col.int': '英語 (INT)', 'lr.col.tr': '翻訳', 'lr.col.state': '状態',
      'lr.mark': 'レビュー済みにする', 'lr.unmark': 'レビューを取り消す', 'lr.revert': '元に戻す',
      'lr.save': '保存 ({n})', 'lr.discard': '編集を破棄', 'lr.discardAsk': '{lang} の未保存の変更 {n} 件をすべて破棄しますか？',
      'lr.count': '{total} 件中 {n} 件', 'lr.progress': '{total} 件中 {reviewed} 件レビュー済み ({pct}%)',
      'lr.more': 'さらに {n} 件表示', 'lr.none': '該当する文はありません。',
      'lr.ph': 'マーカー', 'lr.ph.missing': '訳文に足りないもの: {list}', 'lr.ph.extra': '英語にないもの: {list}',
      'lr.pb.empty': '文が空です。', 'lr.pb.newline': '改行は保存できません。1行のまま、英語と同じマーカーを使ってください。',
      'lr.pb.quote': '文中の引用符は \\" と書いてください。', 'lr.refused': '直すまで、この文は取り込み時に拒否されます。',
      'lr.saved': '{file} を保存しました。管理者に送るか、node tools/loc-review.js import {file} で適用してください。',
      'lr.nothing': '保存する変更はまだありません。', 'lr.kept': '変更は保存か破棄するまでこのブラウザに残ります。',
      'lr.keys': '翻訳欄で Ctrl+Enter を押すとレビュー済みにして次へ進みます。',
      'lr.noData': 'データがありません。先に  node tools/loc-review.js export  を実行してください。',
      'lr.same': '英語と同じ'
    },
    'zh-CN': {
      'lr.title': '翻译审校',
      'lr.intro': '本 Mod 的许多翻译是 AI 草稿。请对照英文逐条检查，必要时修改并标记为已审校。“保存”会下载包含你的修改的文件，维护者用 node tools/loc-review.js import 导入。',
      'lr.lang': '语言', 'lr.pkg': '包', 'lr.pkgAll': '所有包', 'lr.sec': '分区', 'lr.secAll': '所有分区',
      'lr.search': '搜索键和文本', 'lr.stateLabel': '显示',
      'lr.state.todo': '待审校', 'lr.state.draft': '草稿', 'lr.state.stale': '需复查', 'lr.state.reviewed': '已审校',
      'lr.state.missing': '缺失', 'lr.state.edited': '已编辑', 'lr.state.all': '全部',
      'lr.tip.draft': '尚未审校', 'lr.tip.stale': '审校后英文或译文已改变', 'lr.tip.reviewed': '已由母语者审校', 'lr.tip.missing': '没有译文：游戏中显示英文',
      'lr.col.key': '键', 'lr.col.int': '英文 (INT)', 'lr.col.tr': '译文', 'lr.col.state': '状态',
      'lr.mark': '标记为已审校', 'lr.unmark': '撤销审校', 'lr.revert': '还原',
      'lr.save': '保存 ({n})', 'lr.discard': '放弃编辑', 'lr.discardAsk': '放弃 {lang} 的全部 {n} 项未保存修改？',
      'lr.count': '{n} / {total} 条', 'lr.progress': '已审校 {reviewed} / {total} ({pct}%)',
      'lr.more': '再显示 {n} 条', 'lr.none': '没有匹配的文本。',
      'lr.ph': '标记', 'lr.ph.missing': '译文中缺少：{list}', 'lr.ph.extra': '英文中没有：{list}',
      'lr.pb.empty': '文本为空。', 'lr.pb.newline': '无法保存换行：请保持一行，并使用与英文相同的标记。',
      'lr.pb.quote': '文本中的引号请写成 \\"。', 'lr.refused': '修正之前，导入时会拒绝此文本。',
      'lr.saved': '已保存 {file}。请发给维护者，或用 node tools/loc-review.js import {file} 应用。',
      'lr.nothing': '还没有可保存的修改。', 'lr.kept': '在保存或放弃之前，修改会保留在此浏览器中。',
      'lr.keys': '在译文中按 Ctrl+Enter 会标记为已审校并跳到下一条。',
      'lr.noData': '没有数据：请先运行  node tools/loc-review.js export。',
      'lr.same': '与英文相同'
    },
    'zh-TW': {
      'lr.title': '翻譯審校',
      'lr.intro': '本 Mod 的許多翻譯是 AI 草稿。請對照英文逐條檢查，必要時修改並標記為已審校。「儲存」會下載包含你的修改的檔案，維護者用 node tools/loc-review.js import 匯入。',
      'lr.lang': '語言', 'lr.pkg': '套件', 'lr.pkgAll': '所有套件', 'lr.sec': '區段', 'lr.secAll': '所有區段',
      'lr.search': '搜尋鍵與文字', 'lr.stateLabel': '顯示',
      'lr.state.todo': '待審校', 'lr.state.draft': '草稿', 'lr.state.stale': '需複查', 'lr.state.reviewed': '已審校',
      'lr.state.missing': '缺少', 'lr.state.edited': '已編輯', 'lr.state.all': '全部',
      'lr.tip.draft': '尚未審校', 'lr.tip.stale': '審校後英文或譯文已變更', 'lr.tip.reviewed': '已由母語者審校', 'lr.tip.missing': '沒有譯文：遊戲中顯示英文',
      'lr.col.key': '鍵', 'lr.col.int': '英文 (INT)', 'lr.col.tr': '譯文', 'lr.col.state': '狀態',
      'lr.mark': '標記為已審校', 'lr.unmark': '取消審校', 'lr.revert': '還原',
      'lr.save': '儲存 ({n})', 'lr.discard': '放棄編輯', 'lr.discardAsk': '放棄 {lang} 的全部 {n} 項未儲存修改？',
      'lr.count': '{n} / {total} 條', 'lr.progress': '已審校 {reviewed} / {total} ({pct}%)',
      'lr.more': '再顯示 {n} 條', 'lr.none': '沒有符合的文字。',
      'lr.ph': '標記', 'lr.ph.missing': '譯文中缺少：{list}', 'lr.ph.extra': '英文中沒有：{list}',
      'lr.pb.empty': '文字為空。', 'lr.pb.newline': '無法儲存換行：請保持一行，並使用與英文相同的標記。',
      'lr.pb.quote': '文字中的引號請寫成 \\"。', 'lr.refused': '修正之前，匯入時會拒絕此文字。',
      'lr.saved': '已儲存 {file}。請寄給維護者，或用 node tools/loc-review.js import {file} 套用。',
      'lr.nothing': '還沒有可儲存的修改。', 'lr.kept': '在儲存或放棄之前，修改會保留在此瀏覽器中。',
      'lr.keys': '在譯文中按 Ctrl+Enter 會標記為已審校並跳到下一條。',
      'lr.noData': '沒有資料：請先執行  node tools/loc-review.js export。',
      'lr.same': '與英文相同'
    },
    ko: {
      'lr.title': '번역 검토',
      'lr.intro': '이 모드의 번역 중 상당수는 AI 초안입니다. 영어와 비교해 필요하면 고치고 검토 완료로 표시하세요. "저장"을 누르면 변경 내용이 파일로 다운로드되고, 관리자가 node tools/loc-review.js import 로 적용합니다.',
      'lr.lang': '언어', 'lr.pkg': '패키지', 'lr.pkgAll': '모든 패키지', 'lr.sec': '섹션', 'lr.secAll': '모든 섹션',
      'lr.search': '키와 문장 검색', 'lr.stateLabel': '표시',
      'lr.state.todo': '검토 필요', 'lr.state.draft': '초안', 'lr.state.stale': '재확인 필요', 'lr.state.reviewed': '검토 완료',
      'lr.state.missing': '누락', 'lr.state.edited': '편집됨', 'lr.state.all': '전체',
      'lr.tip.draft': '아직 검토되지 않음', 'lr.tip.stale': '검토 후 영어나 번역이 바뀜', 'lr.tip.reviewed': '원어민이 검토함', 'lr.tip.missing': '번역 없음: 게임에서는 영어가 표시됩니다',
      'lr.col.key': '키', 'lr.col.int': '영어 (INT)', 'lr.col.tr': '번역', 'lr.col.state': '상태',
      'lr.mark': '검토 완료로 표시', 'lr.unmark': '검토 취소', 'lr.revert': '되돌리기',
      'lr.save': '저장 ({n})', 'lr.discard': '편집 버리기', 'lr.discardAsk': '{lang}의 저장하지 않은 변경 {n}개를 모두 버릴까요?',
      'lr.count': '{total}개 중 {n}개', 'lr.progress': '{total}개 중 {reviewed}개 검토 완료 ({pct}%)',
      'lr.more': '{n}개 더 보기', 'lr.none': '일치하는 문장이 없습니다.',
      'lr.ph': '마커', 'lr.ph.missing': '번역에 빠진 것: {list}', 'lr.ph.extra': '영어에 없는 것: {list}',
      'lr.pb.empty': '문장이 비어 있습니다.', 'lr.pb.newline': '줄바꿈은 저장할 수 없습니다. 한 줄로 쓰고 영어와 같은 마커를 사용하세요.',
      'lr.pb.quote': '문장 안의 따옴표는 \\" 로 쓰세요.', 'lr.refused': '고치기 전에는 가져오기에서 이 문장이 거부됩니다.',
      'lr.saved': '{file}을(를) 저장했습니다. 관리자에게 보내거나 node tools/loc-review.js import {file} 로 적용하세요.',
      'lr.nothing': '아직 저장할 변경이 없습니다.', 'lr.kept': '변경 내용은 저장하거나 버릴 때까지 이 브라우저에 남습니다.',
      'lr.keys': '번역 칸에서 Ctrl+Enter를 누르면 검토 완료로 표시하고 다음으로 이동합니다.',
      'lr.noData': '데이터가 없습니다. 먼저  node tools/loc-review.js export  를 실행하세요.',
      'lr.same': '영어와 같음'
    },
    ru: {
      'lr.title': 'Проверка перевода',
      'lr.intro': 'Многие переводы мода — черновики, сделанные ИИ. Сравните каждый с английским, исправьте при необходимости и отметьте как проверенный. «Сохранить» скачивает файл с вашими изменениями; сопровождающий применяет его командой node tools/loc-review.js import.',
      'lr.lang': 'Язык', 'lr.pkg': 'Пакет', 'lr.pkgAll': 'Все пакеты', 'lr.sec': 'Раздел', 'lr.secAll': 'Все разделы',
      'lr.search': 'Поиск по ключам и тексту', 'lr.stateLabel': 'Показать',
      'lr.state.todo': 'К проверке', 'lr.state.draft': 'Черновик', 'lr.state.stale': 'Устарело', 'lr.state.reviewed': 'Проверено',
      'lr.state.missing': 'Нет перевода', 'lr.state.edited': 'Изменено', 'lr.state.all': 'Все',
      'lr.tip.draft': 'Ещё не проверено', 'lr.tip.stale': 'После проверки изменился английский текст или перевод',
      'lr.tip.reviewed': 'Проверено носителем языка', 'lr.tip.missing': 'Перевода нет: игра показывает английский',
      'lr.col.key': 'Ключ', 'lr.col.int': 'Английский (INT)', 'lr.col.tr': 'Перевод', 'lr.col.state': 'Состояние',
      'lr.mark': 'Отметить проверенным', 'lr.unmark': 'Отменить проверку', 'lr.revert': 'Вернуть',
      'lr.save': 'Сохранить ({n})', 'lr.discard': 'Отменить правки', 'lr.discardAsk': 'Отменить все несохранённые изменения ({n}) для {lang}?',
      'lr.count': '{n} из {total} текстов', 'lr.progress': 'Проверено {reviewed} из {total} ({pct}%)',
      'lr.more': 'Показать ещё {n}', 'lr.none': 'Ничего не найдено.',
      'lr.ph': 'Маркеры', 'lr.ph.missing': 'Нет в переводе: {list}', 'lr.ph.extra': 'Нет в английском: {list}',
      'lr.pb.empty': 'Текст пуст.', 'lr.pb.newline': 'Перенос строки нельзя сохранить: оставьте текст в одной строке и используйте маркеры из английского.',
      'lr.pb.quote': 'Кавычку внутри текста пишите как \\".', 'lr.refused': 'Пока это не исправлено, импорт отклонит этот текст.',
      'lr.saved': 'Сохранено: {file}. Отправьте файл сопровождающему или примените: node tools/loc-review.js import {file}',
      'lr.nothing': 'Пока нечего сохранять.', 'lr.kept': 'Изменения хранятся в этом браузере, пока вы их не сохраните или не отмените.',
      'lr.keys': 'Ctrl+Enter в поле перевода отмечает его проверенным и переходит к следующему.',
      'lr.noData': 'Нет данных: сначала выполните  node tools/loc-review.js export.',
      'lr.same': 'как в английском'
    }
  };
  return { NAMES, PREFERRED, dict };
});
