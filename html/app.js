// The card next to a plant. It never takes the cursor.
const card = document.getElementById('card')
let labels = {}
const t = (key, ...args) => args.reduce((s, a) => s.replace(/%[sd]/, () => String(a)), labels[key] ?? key).replace(/%%/g, '%')

function h(tag, props, ...kids) {
  const node = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (k === 'class') node.className = v
    else node.setAttribute(k, v)
  }
  for (const kid of kids.flat(Infinity)) if (kid) node.append(kid)
  return node
}

const NS = 'http://www.w3.org/2000/svg'
function icon(d) {
  const root = document.createElementNS(NS, 'svg'), path = document.createElementNS(NS, 'path')
  root.setAttribute('viewBox', '0 0 24 24')
  root.setAttribute('aria-hidden', 'true')
  path.setAttribute('d', d)
  root.append(path)
  return root
}
const LEAF = 'M12 21V9M12 14c-5 0-7-3-7-7 4 0 7 2 7 7zM12 11c0-4 3-7 7-7 0 5-3 7-7 7z'
const DROP = 'M12 3c4 5 6 8 6 11a6 6 0 0 1-12 0c0-3 2-6 6-11z'
const HEART = 'M12 20s-8-5-8-11a4.5 4.5 0 0 1 8-3 4.5 4.5 0 0 1 8 3c0 6-8 11-8 11z'

function row(key, path, value, colour, low) {
  const fill = h('i')
  fill.style.width = `${value}%`
  return h('div', { class: low ? 'row low' : 'row', style: `--c: ${colour}` },
    h('div', { class: 'line' }, icon(path), h('span', {}, t(key)), h('b', {}, `${low ? '! ' : ''}${value}%`)), h('div', { class: 'bar' }, fill))
}

function time(minutes) {
  const hours = Math.floor(minutes / 60)
  return hours ? t('time_hours', hours, minutes % 60) : t('time_minutes', minutes)
}

window.addEventListener('message', ({ data: d }) => {
  if (d.action === 'hide') card.hidden = true
  if (d.action !== 'show') return
  labels = d.labels
  const ripe = d.growth >= 100
  card.replaceChildren(...[
    h('h1', {}, t('card_title')),
    h('div', { class: ripe ? 'state ready' : 'state' }, ripe ? `✓ ${t('card_ready')}` : d.water <= 0 ? t('card_dry') : t('card_left', time(d.left))),
    row('card_growth', LEAF, d.growth, 'var(--teal)'),
    !ripe && row('card_water', DROP, d.water, 'var(--blue)', d.water < 25),
    row('card_health', HEART, d.health, 'var(--yellow)', d.health < 40),
    h('div', { class: 'facts' }, h('span', { class: 'chip' }, t('card_soil', d.soil)), d.fed && h('span', { class: 'chip' }, `✓ ${t('card_fed')}`), d.mine && h('span', { class: 'chip' }, t('card_mine')))].filter(Boolean))
  card.hidden = false
})
