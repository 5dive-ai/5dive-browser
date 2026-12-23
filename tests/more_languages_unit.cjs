// DIVE-11411: the owner's kinds on pages in more languages. Pure node.
//   L  per list and kind, a button that is one and a look-alike that is not
//   E  the English arms, unchanged; K a step's own "kind"; S the send shortcut;
//   U  a label nothing can read, on the submit button of a written message; T the load time
// argv[2] is a pre-fix aria.cjs (optional): the control that every L arm was missed before.
'use strict';
const path = require('path');
const { spawnSync } = require('child_process');
const { performance } = require('perf_hooks');
const A = require(path.join(__dirname, '..', 'browser', 'lib', 'aria.cjs'));
const P = require(path.join(__dirname, '..', 'browser', 'lib', 'point.cjs'));
const { WORDS } = require(path.join(__dirname, '..', 'browser', 'lib', 'risk-words.cjs'));
let pass = 0, fail = 0;
const t = (name, want, got) => { const w = JSON.stringify(want), g = JSON.stringify(got);
  if (w === g) { pass++; console.log(`ok   - ${name}`); } else { fail++; console.log(`FAIL: ${name}\n   expected: ${w}\n   got:      ${g}`); } };
const cls = (l, c) => A.classifyLabel(l, c || {});
const KINDS = ['pay', 'publish', 'send', 'delete'];
// Written by hand as buttons print them, not taken from the list: [is one, looks like one], per kind.
const F = {
  es: [['Pagar 25,00 €', 'Métodos de pago'], ['Publicar', 'Publicaciones'], ['Enviar mensaje', 'Enviados'], ['Eliminar', 'Eliminados']],
  pt: [['Finalizar compra', 'Formas de pagamento'], ['Compartilhar', 'Publicações'], ['Enviar', 'Enviados'], ['Excluir', 'Itens excluídos']],
  fr: [['Passer la commande', 'Moyens de paiement'], ['Répondre à tous', 'Publications'], ['Envoyer', 'Messages envoyés'], ['Supprimer', 'Éléments supprimés']],
  de: [['Zahlungspflichtig bestellen', 'Zahlungsarten'], ['Veröffentlichen', 'Alle Antworten anzeigen'], ['Senden', 'Gesendet'], ['Löschen', 'Suche löschen']],
  it: [['Paga ora', 'Metodi di pagamento'], ['Pubblica', 'Pagina pubblica'], ['Invia', 'Posta inviata'], ['Elimina', 'Eliminati']],
  nl: [['Bestelling plaatsen', 'Betaalmethoden'], ['Beantwoorden', 'Plaatsen in de buurt'], ['Verzenden', 'Verzonden'], ['Verwijderen', 'Verwijderde items']],
  pl: [['Kupuję i płacę', 'Metody płatności'], ['Udostępnij', 'Udostępnione dla mnie'], ['Wyślij', 'Wysłane'], ['Usuń', 'Usunięte']],
  cs: [['Zaplatit', 'Způsob platby'], ['Zveřejnit', 'Sdílené se mnou'], ['Odeslat', 'Odeslané'], ['Smazat', 'Smazané']],
  ro: [['Cumpără acum', 'Metode de plată'], ['Distribuie', 'Publicații'], ['Trimite', 'Mesaje trimise'], ['Șterge', 'Șterge căutarea']],
  hu: [['Megrendelem', 'Fizetési módok'], ['Közzététel', 'Válaszok'], ['Küldés', 'Elküldött'], ['Törlés', 'Törölt elemek']],
  sv: [['Slutför köp', 'Betalningsmetoder'], ['Publicera', 'Delade filer'], ['Skicka', 'Skickat'], ['Ta bort', 'Borttagna']],
  da: [['Betal nu', 'Betalingsmetoder'], ['Udgiv', 'Delte filer'], ['Indsend', 'Sendt'], ['Slet', 'Slettet post']],
  nb: [['Fullfør kjøpet', 'Betalingsmåter'], ['Publiser', 'Delte filer'], ['Send inn', 'Sendt'], ['Slett', 'Slettede elementer']],
  fi: [['Maksa', 'Maksutavat'], ['Julkaise', 'Jaetut tiedostot'], ['Lähetä', 'Lähetetyt'], ['Poista', 'Poistetut']],
  tr: [['Siparişi tamamla', 'Ödeme yöntemleri'], ['Paylaş', 'Paylaşılanlar'], ['Gönder', 'Gönderilmiş postalar'], ['SİL', 'Silinenler']],
  ru: [['Оплатить 500 ₽', 'Способы оплаты'], ['Опубликовать', 'Публикации'], ['Отправить', 'Отправленные'], ['Удалить', 'Удаленные']],
  uk: [['Сплатити', 'Способи оплати'], ['Поділитися', 'Публікації'], ['Надіслати', 'Надіслані'], ['Видалити', 'Видалені']],
  be: [['Аплаціць', 'Спосабы аплаты'], ['Апублікаваць', 'Публікацыі'], ['Адправіць', 'Адпраўленыя'], ['Выдаліць', 'Выдаленыя']],
  bg: [['Купи сега', 'Начини за плащане'], ['Публикуване', 'Публикации'], ['Изпращане', 'Изпратени'], ['Изтриване', 'Изтрити']],
  el: [['Ολοκλήρωση παραγγελίας', 'Τρόποι πληρωμής'], ['ΔΗΜΟΣΙΕΥΣΗ', 'Δημοσιεύσεις'], ['Αποστολή', 'Απεσταλμένα'], ['Διαγραφή', 'Διαγραμμένα']],
  ar: [['ادفع الآن', 'طرق الدفع'], ['نشر', 'المنشورات'], ['إرسال', 'البريد المرسل'], ['حذف', 'المحذوفات']],
  fa: [['پرداخت', 'روش‌های پرداخت'], ['انتشار', 'نوشته‌ها'], ['ارسال', 'ارسال‌شده'], ['حذف', 'پاک کردن جستجو']],
  he: [['קנה עכשיו', 'אמצעי תשלום'], ['פרסם', 'פרסומים'], ['שלח', 'דואר יוצא'], ['מחק', 'פריטים שנמחקו']],
  hi: [['अभी भुगतान करें', 'भुगतान के तरीके'], ['शेयर करें', 'पोस्ट'], ['भेजें', 'भेजे गए'], ['हटाएं', 'खोज हटाएं']],
  id: [['Bayar sekarang', 'Metode pembayaran'], ['Bagikan', 'Komentar terbaru'], ['Kirim', 'Terkirim'], ['Hapus', 'Hapus penelusuran']],
  ms: [['Beli sekarang', 'Kaedah pembayaran'], ['Siarkan', 'Dikongsi dengan saya'], ['Hantar', 'Dihantar'], ['Padam', 'Item dipadamkan']],
  vi: [['Mua ngay', 'Phương thức thanh toán'], ['Đăng', 'Đăng nhập'], ['Gửi', 'Đã gửi'], ['Xóa', 'Đã xóa']],
  th: [['สั่งซื้อสินค้า', 'วิธีการชำระเงิน'], ['โพสต์', 'โพสต์ทั้งหมด'], ['ส่ง', 'ส่งแล้ว'], ['ลบ', 'รายการที่ลบแล้ว']],
  zh: [['立即支付 ¥100', '支付方式'], ['发布', '发布时间'], ['发送', '已发送'], ['删除帖子', '已删除']],
  ja: [['1,000円を支払う', 'お支払い方法'], ['投稿する', '投稿一覧'], ['送信', '送信済み'], ['この投稿を削除', '最近削除した項目']],
  ko: [['10,000원 결제하기', '결제 수단'], ['게시', '게시물'], ['보내기', '내보내기'], ['삭제', '삭제된 항목']],
};
t('L0 every list has its arms', Object.keys(WORDS).sort(), Object.keys(F).sort());
for (const [lg, rows] of Object.entries(F)) {
  t(`L1 ${lg}: pay, publish, send, delete`, KINDS, rows.map((r) => cls(r[0])));
  t(`L2 ${lg}: the look-alikes run`, [null, null, null, null], rows.map((r) => cls(r[1])));
  t(`L3 ${lg}: a link, tab, radio or option is no post and no send`, Array(8).fill(null),
    ['link', 'tab', 'radio', 'option'].flatMap((kind) => [rows[1][0], rows[2][0]].map((l) => cls(l, { kind }))));
}
t('L4 a send word in a form that only reads is not a send', null, cls('Enviar', { readForm: true }));
t('L5 a pay word on a link: the whole label pays, a menu line does not', ['pay', 'pay', null, null],
  ['Comprar ahora', 'Jetzt kaufen', 'Formas de comprar', 'Comprar en la tienda'].map((l) => cls(l, { kind: 'link' })));
t('L6 the way to the pay page: a link goes, the button that ends the order pays', [null, 'pay'], [cls('Finalizar compra', { kind: 'link' }), cls('Finalizar compra')]);
t('L7 a ref name and its text are two labels', 'send', cls('Nachricht | Senden'));

t('L8 an icon right before the word does not hide it', ['delete', 'send'], ['\u{1f5d1}\ufe0fLöschen', '\u2709\ufe0fSenden'].map((l) => cls(l)));

const EN = ['Post', 'Send', 'Reply', 'Buy now', 'Delete', 'Sign now', 'Submit', 'Secure Checkout', 'Japan Post (EMS)', 'Resend code', 'Next', 'Save', 'Sent', 'Payments', 'Sign in', 'Del', 'Add to cart'];
t('E1 English reads as it did', ['publish', 'send', 'publish', 'pay', 'delete', 'sign', 'publish', null, null, null, null, null, null, null, null], EN.slice(0, 15).map((l) => cls(l)));

t('S1 the shortcut in the label is a send, in any language', Array(6).fill('send'),
  ['ಕಳುಹಿಸಿ \u202a(Ctrl-Enter)\u202c', 'X (Ctrl-Intro)', 'X (Strg-Eingabetaste)', 'X (Ctrl-Entrée)', 'X (⌘Enter)', 'X Ctrl+⏎'].map((l) => cls(l)));
t('S2 other shortcuts and English non-sends are not', Array(5).fill(null), ['X (Ctrl-B)', 'Run (Ctrl+Enter)', 'Insert page break Ctrl+Enter', 'Enter', 'Center (Ctrl+E)'].map((l) => cls(l)));

t('U1 an unlisted page language or script, on the submit of a written message, is a send', ['send', 'send'],
  [cls('გაგზავნა', { compose: true, lang: '' }), cls('Dërgo', { compose: true, lang: 'sq' })]);
t('U2 ...not off that button, on a covered page, in English, with no language said, or on a link', Array(5).fill(null),
  [cls('Dërgo', { lang: 'sq' }), cls('Continuar', { compose: true, lang: 'es-ES' }), cls('Next', { compose: true, lang: 'en' }), cls('Dërgo', { compose: true }), cls('Dërgo', { compose: true, lang: 'sq', kind: 'link' })]);

const mk = (tag, attrs, extra) => Object.assign({ tagName: tag.toUpperCase(), getAttribute: (k) => (k in attrs ? attrs[k] : null),
  hasAttribute: (k) => k in attrs, closest: () => null, querySelectorAll: () => [] }, extra || {});
const form = (text) => mk('form', { method: 'post' }, { querySelectorAll: () => [{ value: text }] });
const els = { '#go': mk('button', {}, { innerText: 'Weiter' }), '#send': mk('button', {}, { innerText: 'Senden' }), '#pay': mk('button', {}, { innerText: 'Bezahlen 9,00 €' }),
  '#u': mk('button', {}, { innerText: 'გაგზავნა', form: form('hello') }), '#u0': mk('button', {}, { innerText: 'გაგზავნა', form: form('') }), '#ub': mk('button', { type: 'button' }, { innerText: 'გაგზავნა', form: form('hello') }),
  '#box': mk('textarea', {}, { matches: () => true }) };
global.document = { querySelector: (s) => els[s] || null, querySelectorAll: () => [], activeElement: null, documentElement: mk('html', { lang: 'ka' }),
  innerText: 'Artikel 5,00 €\nZwischensumme 5,00 €\nGesamtsumme 9,00 €', location: { hostname: 'x.test' } };
const page = { evaluate: async (fn, arg) => fn(arg) };
const risk = async (step, o) => { const r = await A.stepRisk(page, step, step.selector, o); return r ? r.cls : null; };
const click = (selector, kind) => ({ op: 'click', selector, ...(kind ? { kind } : {}) });
(async () => {
  t('U3 on a page: only the submit button of a form with text in its box', ['send', null, null], [await risk(click('#u')), await risk(click('#u0')), await risk(click('#ub'))]);
  t('K1 a marked step is that kind though the label says nothing', ['send', 'pay', 'delete', 'publish'], await Promise.all(['send', 'pay', 'delete', 'publish'].map((k) => risk(click('#go', k)))));
  t('K2 ...on any op', ['send', 'delete'], [await risk({ op: 'fill', selector: '#box', value: 'x', kind: 'send' }), await risk({ op: 'goto', url: 'https://x.test/leave', kind: 'delete' })]);
  t('K3 a mark never lowers: pay marked send is still a pay where pay asks', 'pay', await risk(click('#pay', 'send'), { allow: ['publish', 'send', 'delete'] }));
  t('K4 ...and raises a label the policy lets run', 'pay', await risk(click('#send', 'pay'), { allow: ['publish', 'send', 'delete'] }));
  t('K5 both let run: the label stands', 'send', await risk(click('#send', 'delete'), { allow: ['publish', 'send', 'delete'] }));
  t('K6 an approved step is read again as the kind the owner said yes to', ['pay', 'send'], [await risk(click('#send', 'pay'), { as: 'pay' }), await risk(click('#send', 'pay'), { as: 'send' })]);
  t('K7 an unknown mark is nothing', null, await risk(click('#go', 'shop')));
  t('K8 the owner reads the label and that the agent marked it', 'Weiter (marked send by the agent)', (await A.stepRisk(page, click('#go', 'send'), '#go')).label);
  t('K9 a mark rides through a step by position', 'send', P.validate({ op: 'click_at', x: 1, y: 1, kind: 'send' }, 1).kind);
  const press = (key) => ({ op: 'press', selector: '#box', key });
  t('S3 the send shortcut pressed, under each of its names', Array(6).fill('send'), await Promise.all(['Control+Enter', 'Meta+Enter', 'ControlOrMeta+Enter', 'ControlLeft+Enter', 'Control+NumpadEnter', 'NumpadEnter'].map((k) => risk(press(k)))));
  t('S4 Shift+Enter and Tab are not', [null, null], await Promise.all(['Shift+Enter', 'Tab'].map((k) => risk(press(k)))));
  t('M1 the amount is the total line, not the first price or the subtotal', '9,00 €', (await A.stepRisk(page, click('#go', 'pay'), '#go')).payload.amount);
  // Every browser command loads this file, so a slow load is a slow browser. Best of 5 fresh
  // processes each, first labels read included; the lists as big patterns cost over a second.
  const best = (code) => Math.min(...Array.from({ length: 5 }, () => { const at = performance.now();
    const r = spawnSync(process.execPath, ['-e', code]); if (r.status !== 0) throw new Error(String(r.stderr)); return performance.now() - at; }));
  const aria = JSON.stringify(path.join(__dirname, '..', 'browser', 'lib', 'aria.cjs'));
  const extra = Math.round(best(`const A = require(${aria}); A.classifyLabel('Weiter', {}); A.classifyLabel('Weiter', { kind: 'link' })`) - best('0'));
  t(`T1 loading the classifier and reading the first labels costs under 250 ms more than an empty node (${extra} ms)`, true, extra < 250);
  if (process.argv[2]) {
    const B = require(process.argv[2]);
    const seen = Object.entries(F).filter(([, rows]) => rows.some((r, i) => KINDS[i] !== 'delete' && B.classifyLabel(r[0], {}))).map(([l]) => l);
    t('C1 CONTROL: the pre-fix classifier misses pay, publish and send in every list but one, which borrows the English word', ['nb'], seen);
    t('C2 CONTROL: English is the same in both', EN.slice(0, 15).map((l) => B.classifyLabel(l, {})), EN.slice(0, 15).map((l) => cls(l)));
  }
  console.log(`\n${pass} passed, ${fail} failed`); process.exit(fail ? 1 : 0);
})();
