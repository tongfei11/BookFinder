// Run with node --test test/transfer_web_test.cjs
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const vm = require('node:vm');

test('e-ink browser without replaceChildren or padStart renders, filters and refreshes', async () => {
  const html = readFileSync('assets/transfer/index.html', 'utf8');
  const script = html.split('<script>')[1].split('</script>')[0];
  const nodes = {};
  const element = () => ({
    children: [], value: '', style: { setProperty() {} },
    set textContent(value) { this.text = value; this.children = []; },
    get textContent() { return this.text; },
    append(...items) { this.children.push(...items); },
    setAttribute() {}, addEventListener() {},
  });
  const document = {
    getElementById: id => nodes[id] || (nodes[id] = element()),
    createElement: element, createElementNS: element, querySelectorAll: () => [],
  };
  const books = Array.from({ length: 13 }, (_, id) => ({
    id, name: id + '.epub', title: '书籍' + id, time: 1700000000000, size: 1024,
  }));
  const fetch = async () => ({ ok: true, json: async () => ({ books, types: ['epub'] }) });
  await vm.runInNewContext('delete String.prototype.padStart;\n' + script, { document, fetch });
  assert.equal(nodes.count.textContent, '共 13 本');
  assert.equal(nodes.books.children.length, 13, nodes.notice.textContent);
  assert.equal(nodes.books.children[12].children[2].href, '/book/12/12.epub');
  nodes.q.value = '书籍12';
  nodes.q.oninput();
  assert.equal(nodes.books.children.length, 1);
  nodes.q.value = '';
  await nodes.refresh.onclick();
  assert.equal(nodes.books.children.length, 13);
  assert.equal(nodes.notice.textContent, '');
});
