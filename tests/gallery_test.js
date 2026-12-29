// Run after gallery.py: node tests/gallery_test.js
// Exercise the bundled offline preview's own handlers, with no browser or radio.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

const html = fs.readFileSync(path.join(__dirname, '../dist/EssenTune-Preview.html'), 'utf8');
const ids = Array.from(html.split('<script>')[0].matchAll(/\bid="([^"]+)"/g), m => m[1]);
const script = html.match(/<script>([\s\S]*?)<\/script>/)?.[1];
if (!script) throw Error('Missing preview script. Regenerate EssenTune-Preview.html.');

// Keep all the event callbacks and DOM objects inside the fresh VM context.
function installDOM(ids) {
  globalThis.location = {hash: initialHash};
  class Element {
    children = [];
    style = {};
    attributes = {};
    append(...nodes) { this.children.push(...nodes); }
    replaceChildren(...nodes) { this.children = nodes; }
    setAttribute(name, value) { this.attributes[name] = String(value); }
    removeAttribute(name) { delete this.attributes[name]; }
    click() { this.onclick(); }
    focus() { document.activeElement = this; }
    blur() { document.activeElement = null; }
  }
  const nodes = new Map(ids.map(id => [id, new Element()]));
  globalThis.Option = class {
    constructor(text, value) { this.text = text; this.value = String(value); }
  };
  globalThis.document = {
    createElement: () => new Element(),
    getElementById: id => nodes.get(id),
    addEventListener(type, handler) { this['on' + type] = handler; },
  };
}

function testPreview() {
  const get = id => document.getElementById(id);
  const screen = get('screen'), menu = get('menu'), targets = get('targets');
  const titles = menu.children.flatMap(group => group.children.map(option => option.text));
  const cards = get('themes').children;
  const home = '홈', back = 'Back · 홈으로 돌아가기';
  const save = 'Back up · 백업 슬롯', restore = 'Restore · 복구 슬롯';
  const slots = ['Original', 'Previous', 'Custom 1', 'Custom 2', 'Custom 3'];
  function check(ok, message) {
    if (!ok) throw Error((screen.alt || 'initialization') + ' / ' + message);
  }
  function expect(title) {
    check(get('stopped').hidden && !screen.attributes['aria-hidden'], 'unexpected EXIT');
    check(screen.src.startsWith('data:image/png;base64,iVBOR'), 'missing embedded PNG');
    check(screen.alt === get('name').textContent + ' · ' + title, 'expected ' + title);
    check(titles[menu.value] === title, 'menu selection mismatch');
  }
  function tap(label, parent = targets) {
    const matches = parent.children.filter(b => (b.attributes['aria-label'] || b.textContent) === label);
    check(matches.length === 1, 'expected one control for ' + label);
    matches[0].click();
  }
  function key(key, target = document) {
    let handled = false;
    document.onkeydown({key, target, preventDefault() { handled = true; }});
    check(handled === (target !== menu), 'key handling ' + key);
  }
  function stopped() {
    check(!get('stopped').hidden && screen.attributes['aria-hidden'] === 'true', 'EXIT overlay');
    check(targets.children.length === 0 && document.activeElement === get('reopen'), 'EXIT focus');
  }
  function theme(index) {
    check(Number(get('number').textContent) === index + 1, 'theme order');
    cards.forEach((b, i) => check(b.attributes['aria-pressed'] === String(i === index), 'theme focus'));
  }

  expect(home);
  if (location.hash) {
    theme(11);
    check(get('name').textContent === 'V-Fin', 'V-Fin direct link');
    tap('SD 자동 백업 실패', get('errors'));
    theme(11);
    expect('SD 자동 백업 실패');
    return 'PASS gallery: #theme=12 opens V-Fin';
  }
  theme(10);
  check(cards.length === 14 && get('name').textContent === 'Hot Pink', 'starting theme');
  const homes = new Set();
  for (let i = 0; i < 14; i++) {
    const index = (10 + i) % 14;
    theme(index);
    expect(home);
    homes.add(screen.src);
    tap('기체 이름 · 외관 설정');
    expect('외관 설정');
    tap('홈으로 돌아가기');
    tap('EXIT · 도구 종료');
    stopped();
    get('reopen').click();
    expect(home);
    theme(index);

    tap(save);
    expect(save);
    check(targets.children.length === 4, 'only three writable slots plus Back');
    const confirmations = new Set();
    for (const name of slots.slice(2)) {
      tap(name + ' 저장 확인');
      expect(name + ' · 저장 확인');
      confirmations.add(screen.src);
      if (name === 'Custom 2') key('Escape');
      else tap('슬롯 목록으로 돌아가기');
      expect(save);
    }
    check(confirmations.size === 3, 'identical custom confirmation images');
    tap(back);
    tap(restore);
    expect(restore);
    for (const name of slots) {
      tap(name + ' · 비어 있음');
      check(get('hint').textContent.startsWith(name + ' 슬롯에 백업이 없습니다.'), 'empty ' + name);
      expect(restore);
    }
    tap(back);
    tap('로고 · 다음 테마');
  }
  check(homes.size === 14, 'identical theme images');
  theme(10);
  key('ArrowRight'); theme(11);
  key('ArrowLeft'); theme(10);
  key('ArrowDown', menu); expect(home);
  key('ArrowDown'); expect('Status');
  key('ArrowUp'); expect(home);
  tap('PIDs');
  key('PageDown'); expect('PIDs · Control');
  tap('다음 PID 그룹'); expect('PIDs · TPA');
  key('PageUp'); expect('PIDs · Control');
  key('Home'); expect(home);
  key('Escape'); stopped();
  key('Escape'); expect(home);

  const examples = get('extras'), errors = get('errors').children;
  check(errors.length === 7, 'expected seven error examples');
  const buttons = [...examples.children, ...errors];
  const captures = new Map(buttons.map(b => [b, new Set()]));
  const populated = '복구 슬롯 예시';
  for (const [index, card] of cards.entries()) {
    card.click();
    const alerts = new Set();
    for (const b of buttons) {
      b.click(); theme(index); expect(b.textContent);
      check(b.attributes['aria-pressed'] === 'true', 'example focus');
      const capture = screen.src;
      captures.get(b).add(capture);
      if (errors.includes(b)) {
        alerts.add(capture);
        tap('홈으로 돌아가기');
      } else key('Home');
      expect(home);
      menu.value = String(titles.indexOf(b.textContent));
      menu.onchange();
      theme(index); expect(b.textContent);
      check(screen.src === capture, 'example changed via menu');
      if (errors.includes(b)) key('Escape');
      else key('Home');
      expect(home);
    }
    check(alerts.size === 7, 'identical error images');
    for (const label of ['첫 수동 백업', 'Custom 1 덮어쓰기']) {
      tap(label, examples); expect(label);
      key('Escape'); expect(save);
    }
    tap(populated, examples); theme(index);
    for (const name of slots.slice(0, 3)) {
      expect(populated);
      tap(name + ' 복구 확인'); expect(name + ' 복구 확인');
      if (name === 'Previous') key('Escape');
      else tap('슬롯 목록으로 돌아가기');
    }
    for (const name of slots.slice(3)) {
      tap(name + ' · 비어 있음'); expect(populated);
    }
    tap(back); expect(home);
  }
  for (const [b, frames] of captures) check(frames.size === 14, 'missing theme image for ' + b.textContent);
  return 'PASS gallery: 14 themes, appearance, EXIT, keyboard, 42 custom confirmations, restore slots, 98 alerts';
}

const source = "'use strict';\n(" + installDOM + ')(' + JSON.stringify(ids) + ');\n' + script + '\n;(' + testPreview + ')();';
const test = new vm.Script(source, {filename: 'EssenTune-Preview.html', displayErrors: false});
for (const initialHash of ['', '#theme=12']) {
  console.log(test.runInNewContext({initialHash}, {
    timeout: 5000, displayErrors: false, contextCodeGeneration: {strings: false, wasm: false},
  }));
}
