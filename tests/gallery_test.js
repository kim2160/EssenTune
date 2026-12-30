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
  const more = '추가 설정', returnMore = '추가 설정으로 돌아가기';
  const sections = [
    ['GPS Rescue', ['Return', 'Approach', 'Throttle', 'Read only']],
    ['GPS PIDs', ['Throttle', 'Velocity']],
    ['Battery', ['']], ['Failsafe', ['Stage 2', 'Landing']], ['Receiver', ['Sticks', 'Smoothing']],
  ];
  const types = ['Betaflight', 'RaceFlight', 'KISS', 'Actual', 'Quick'];
  const picker = 'Rates · Rate type', position = 'OSD · 위치 편집';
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
  function tapAt(label, x, y) {
    const hit = targets.children.filter(b => {
      const s = b.style;
      const left = parseFloat(s.left)*4.8, top = parseFloat(s.top)*3.2;
      return x >= left && x < left+parseFloat(s.width)*4.8 &&
             y >= top && y < top+parseFloat(s.height)*3.2;
    });
    check(hit.length === 1 && hit[0].attributes['aria-label'] === label, 'tap position ' + label);
    hit[0].click();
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
  theme(0);
  check(cards.length === 14 && get('name').textContent === 'Pulse', 'starting theme');
  check(titles.length === 64 && new Set(titles).size === 64, 'expected 64 distinct pages');
  check(!get('prev') && !get('next'), 'unneeded theme arrows');
  const demos = ['데모 · Nova 5', '데모 · 추가 설정', '데모 · VBAT Scale', '데모 · 종료 확인'];
  const demoShots = new Set();
  const homes = new Set();
  const settingsImages = new Map(), detailImages = new Map();
  function record(title, captures = settingsImages) {
    expect(title);
    check(get('settings').attributes['aria-pressed'] === String(captures === settingsImages), 'second home focus');
    if (!captures.has(title)) captures.set(title, new Set());
    captures.get(title).add(screen.src);
  }
  for (let i = 0; i < 14; i++) {
    theme(i);
    expect(home);
    homes.add(screen.src);
    for (const [x,y,w,h] of boxes[i]) {
      check(x+w<=316 || y+h<=260,'PAGE 1/2 overlaps a home control');
    }
    check(boxes[i][9][0]+boxes[i][9][2]<=boxes[i][10][0],'backup overlaps restore');
    tap('기체 이름 · 외관 설정');
    expect('외관 설정');
    const j=(i+1)%14;
    const nextName=themes[j];
    tapAt(nextName,25+33*j,144); theme(j);
    tapAt('Cancel',86,292); expect(home); theme(i);
    tap('기체 이름 · 외관 설정');
    tapAt(nextName,25+33*j,144); theme(j);
    tapAt('Start Demo',394,28); expect(demos[0]); demoShots.add(screen.src);
    tapAt(demos[1],454,289); expect(demos[1]); demoShots.add(screen.src);
    tapAt('Battery',125,163); expect(demos[2]); demoShots.add(screen.src);
    tapAt('데모 추가 설정으로 돌아가기',47,24); expect(demos[1]);
    tapAt('PAGE · 데모 홈',24,295); expect(demos[0]);
    tap('EXIT · 데모 종료'); expect(demos[3]); demoShots.add(screen.src);
    tapAt('Cancel',108,289); expect(demos[0]);
    key('PageDown'); expect(demos[1]); key('PageUp'); expect(demos[0]);
    key('Escape'); expect(demos[3]); tapAt('Exit Demo',338,292); expect(home); theme(i);
    tap('기체 이름 · 외관 설정');
    tap('홈으로 돌아가기');
    tap('EXIT · 도구 종료');
    stopped();
    get('reopen').click();
    expect(home);
    theme(i);

    tapAt(more,456,290); record(more);
    const frames = new Set([screen.src]);
    for (const [index,[name,groups]] of sections.entries()) {
      const labels = groups.map(group => group ? name + ' · ' + group : name);
      tapAt(name,index===4?435:122+(index%2)*236,90+Math.floor(index/2)*73);
      for (const [j,label] of labels.entries()) {
        record(label);
        frames.add(screen.src);
        if (groups.length > 1) {
          if (j%2) key('PageDown');
          else tapAt('다음 ' + name + ' 그룹',449,27);
        }
      }
      expect(labels[0]);
      if (groups.length > 1) {
        tapAt('이전 ' + name + ' 그룹',268,27); expect(labels.at(-1));
        key('PageUp'); expect(labels.at(-2));
      }
      tapAt(returnMore,46,27); expect(more);
      menu.value = String(titles.indexOf(labels.at(-1)));
      menu.onchange(); expect(labels.at(-1));
      key('Escape'); expect(more);
    }
    check(frames.size === 12, 'second home must have eleven distinct subpages');
    tapAt('홈으로 돌아가기',50,27); expect(home);
    key('PageDown'); expect(more); key('PageUp'); expect(home);
    get('settings').click(); expect(more);
    tapAt('PAGE · 홈으로 돌아가기',23,295); expect(home);
    key('PageUp'); expect(more); key('Escape'); expect(home);
    check(get('settings').attributes['aria-pressed'] === 'false', 'first home focus');
    theme(i);

    tap('Rates'); key('PageDown'); expect('스로틀');
    tapAt('다음 Rates 그룹',449,27); record(picker,detailImages);
    const dialogs = new Set();
    for (const [j,type] of types.entries()) {
      tapAt(type,84+j%3*156,108+Math.floor(j/3)*60);
      if (type === 'Actual') {
        check(get('hint').textContent.startsWith('Actual'), 'active rate type');
      } else {
        record('Rates · ' + type + ' 변경 확인',detailImages);
        dialogs.add(screen.src);
        if (j%2) key('Escape');
        else tapAt('Rate type으로 돌아가기',65,287);
      }
      expect(picker);
    }
    check(dialogs.size === 4,'rate type confirmations must identify their target');
    key('PageDown'); expect('Rates');
    tapAt('이전 Rates 그룹',268,27); expect(picker);
    key('Escape'); expect(home);
    tap('OSD'); tapAt(position,358,135); record(position,detailImages);
    if (i%2) key('Escape');
    else tapAt('OSD로 돌아가기',65,287);
    expect('OSD'); tap(back); expect(home);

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
  check(demoShots.size===56, 'missing demo frames');
  check(settingsImages.size === 12 && detailImages.size === 6, 'incomplete settings preview');
  for (const [name,frames] of [...settingsImages,...detailImages]) {
    check(frames.size === 14, 'missing theme image for ' + name);
  }
  theme(0);
  key('ArrowRight'); theme(1);
  key('ArrowLeft'); theme(0);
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
  return 'PASS gallery: 14 themes, 56 demo screens, 168 additional settings screens, 70 rate type screens, 14 OSD position screens, appearance, EXIT, keyboard, 42 custom confirmations, restore slots, 98 alerts';
}

const source = "'use strict';\n(" + installDOM + ')(' + JSON.stringify(ids) + ');\n' + script + '\n;(' + testPreview + ')();';
const test = new vm.Script(source, {filename: 'EssenTune-Preview.html', displayErrors: false});
for (const initialHash of ['', '#theme=12']) {
  console.log(test.runInNewContext({initialHash}, {
    timeout: 5000, displayErrors: false, contextCodeGeneration: {strings: false, wasm: false},
  }));
}
