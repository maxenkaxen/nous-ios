import { Component, html } from './preact.js'

/** Chattens innehåll. Den följer med ner när något kommer, om man inte har rullat upp för att läsa. */
export class Scroll extends Component {
  near = true
  down() { if (this.el) this.el.scrollTop = this.el.scrollHeight }
  componentDidMount() { this.down(); this.size = new ResizeObserver(() => { if (this.near) this.down() }); this.size.observe(this.el) }
  componentDidUpdate(before) { if (before.id !== this.props.id) this.near = true; if (before.id !== this.props.id || (before.mark !== this.props.mark && (this.near || this.props.jump))) this.down() }
  componentWillUnmount() { this.size.disconnect() }
  heard = () => { const { scrollTop, scrollHeight, clientHeight } = this.el; this.near = scrollHeight - scrollTop - clientHeight < 90 }
  // Man kommer ner från tangentbordet genom att trycka eller dra ovanför fältet.
  begin = e => { this.at = e.touches[0].clientY }
  move = e => { if (Math.abs(e.touches[0].clientY - this.at) > 24) document.activeElement?.blur() }
  render({ children, style }) {
    return html`<main ref=${el => { if (el) this.el = el }} onScroll=${this.heard} onTouchStart=${this.begin} onTouchMove=${this.move} onClick=${e => { if (!e.target.closest('button, a') && !String(getSelection())) document.activeElement?.blur() }} style=${`flex: 1; min-height: 0; overflow-y: auto; display: flex; flex-direction: column; ${style}`}>${children}</main>`
  }
}
