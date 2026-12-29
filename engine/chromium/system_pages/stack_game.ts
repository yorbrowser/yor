// The game of the page without internet, in place of the dinosaur's. Nothing on the page shows it: at the space bar the
// page's own lines become slabs and its icon the one that slides over them, to be let go in time. What sticks out is cut.
// The colours go from blue to violet to pink as the tower rises.

const TALL = 20;
const ROW = TALL + 3;
const ROUND = 7;
/** The first slabs' width, and how far to each side one slides. */
const FIRST = 170;
const REACH = 128;
/** This near is as good as right over it. */
const NEAR = 5;
/** The slabs the page's lines make: none is a point. */
const GROUND = 3;

interface Slab {
  x: number;
  wide: number;
}
/** What fell, from the middle of slab `n`'s row. */
interface Fall extends Slab {
  y: number;
  n: number;
  speed: number;
  turn: number;
  side: number;
  alpha: number;
}

/** The game without its picture. */
export class Stack {
  on = false;
  over = false;
  /** 0 to 1: the page's lines on their way to their places. */
  grown = 0;
  slabs: Slab[] = [];
  x = 0;
  wide = FIRST;
  falls: Fall[] = [];
  /** Around a slab let go right over the one below. */
  ring: {n: number, time: number}|null = null;
  landed = 1;
  best = 0;
  private side_ = 1;
  private speed_ = 0;
  private row_ = 0;
  private time_ = 0;
  private wait_ = 0;

  get score(): number {
    return Math.max(0, this.slabs.length - GROUND);
  }

  get top(): Slab {
    return this.slabs[this.slabs.length - 1]!;
  }

  /** True when it starts a game. */
  press(): boolean {
    if (!this.on) {
      // Not the press that came too late.
      if (this.time_ < this.wait_) {
        return false;
      }
      this.grown = this.over ? 1 : 0;
      this.on = true;
      this.over = false;
      this.slabs = Array.from({length: GROUND}, () => ({x: 0, wide: FIRST}));
      this.wide = FIRST;
      this.x = -REACH;
      this.side_ = 1;
      this.speed_ = 0.15;
      this.row_ = 0;
      this.falls = [];
      this.ring = null;
      return true;
    }
    if (this.grown === 1) {
      this.drop_();
    }
    return false;
  }

  leave() {
    this.on = this.over = false;
  }

  private drop_() {
    const top = this.top;
    const n = this.slabs.length;
    const off = this.x - top.x;
    const side = Math.sign(off);
    const kept = this.wide - Math.abs(off);
    const falls = (x: number, wide: number) => this.falls.push(
        {x, wide, n, side, y: n * ROW, speed: 0, turn: 0, alpha: 1});
    if (kept <= 0) {
      falls(this.x, this.wide);
      this.on = false;
      this.over = true;
      this.best = Math.max(this.best, this.score);
      this.wait_ = this.time_ + 500;
      return;
    }
    let x = top.x;
    if (Math.abs(off) <= NEAR) {
      this.row_++;
      if (this.row_ > 4) {
        this.wide = Math.min(FIRST, this.wide + 8);
      }
      this.ring = {n, time: 0};
    } else {
      this.row_ = 0;
      x += off / 2;
      falls(x + side * this.wide / 2, Math.abs(off));
      this.wide = kept;
    }
    this.slabs.push({x, wide: this.wide});
    this.landed = 0;
    this.side_ = n % 2 ? 1 : -1;
    this.x = x - this.side_ * REACH;
    this.speed_ = Math.min(0.34, 0.15 + this.score * 0.0045);
  }

  step(ms: number) {
    this.time_ += ms;
    this.landed = Math.min(1, this.landed + ms / 180);
    if (this.on && this.grown < 1) {
      this.grown = Math.min(1, this.grown + ms / 620);
    } else if (this.on) {
      const middle = this.top.x;
      this.x += this.side_ * this.speed_ * ms;
      if ((this.x - middle) * this.side_ > REACH) {
        this.x = middle + this.side_ * REACH;
        this.side_ = -this.side_;
      }
    }
    for (const fall of this.falls) {
      fall.speed += 0.0011 * ms;
      fall.y -= fall.speed * ms;
      fall.x += fall.side * 0.03 * ms;
      fall.turn += fall.side * 0.0016 * ms;
      fall.alpha = Math.max(0, fall.alpha - ms / 620);
    }
    this.falls = this.falls.filter(fall => fall.alpha > 0);
    if (this.ring && (this.ring.time += ms / 420) > 1) {
      this.ring = null;
    }
  }
}

export class StackGame {
  readonly stack = new Stack();
  private readonly canvas_: HTMLCanvasElement;
  private readonly pen_: CanvasRenderingContext2D;
  private readonly asks_: string;
  private readonly dark_ = window.matchMedia('(prefers-color-scheme: dark)');
  private readonly calm_ =
      window.matchMedia('(prefers-reduced-motion: reduce)');
  /** Where the page's lines were, from its foot up, and its icon. */
  private from_: DOMRect[] = [];
  /** How large the game's measures are here, and the page in them. */
  private unit_ = 1;
  private wide_ = 0;
  private high_ = 0;
  private floor_ = 0;
  private camera_ = 0;
  private zoom_ = 1;
  private last_ = 0;
  private drawing_ = false;
  private away_ = false;

  /** `asks`: Chromium's own "Press space to play", in the reader's language. */
  constructor(asks: string) {
    this.asks_ = asks;
    this.canvas_ = document.createElement('canvas');
    this.canvas_.id = 'stack-game';
    this.pen_ = this.canvas_.getContext('2d')!;
    document.body.append(this.canvas_);
    window.initializeEasterEggHighScore = score => {
      this.stack.best = Math.max(this.stack.best, score);
    };
    document.addEventListener('keydown', e => this.onKey_(e));
    this.canvas_.addEventListener('pointerdown', () => this.press_());
    window.addEventListener('blur', () => {
      this.away_ = true;
    });
    window.addEventListener('focus', () => {
      this.away_ = false;
    });
  }

  private onKey_(e: KeyboardEvent) {
    if (e.ctrlKey || e.altKey || e.metaKey) {
      return;
    }
    const shown = this.stack.on || this.stack.over;
    if (e.code === 'Escape' && shown) {
      this.stack.leave();
      this.show_();
    } else if (
        e.code === 'Space' &&
        // A button that has the keyboard keeps its own space bar.
        (shown ||
         !(e.target instanceof Element && e.target.closest('button, a')))) {
      e.preventDefault();
      if (!e.repeat) {
        this.press_();
      }
    }
  }

  private press_() {
    this.away_ = false;
    const best = this.stack.best;
    if (!this.stack.on && !this.stack.over) {
      this.from_ =
          ['.error-code', '#suggestions-list li', 'h1', '.icon']
              .map(line => this.box_(line));
    }
    if (this.stack.press()) {
      window.errorPageController?.trackEasterEgg();
      if (this.calm_.matches) {
        this.stack.grown = 1;
      }
      this.show_();
    }
    if (this.stack.best > best) {
      window.errorPageController?.updateEasterEggHighScore(this.stack.best);
    }
  }

  /** The words' own box in the line: a line is as wide as the page. */
  private box_(line: string): DOMRect {
    const node = document.querySelector(line);
    if (!node) {
      return new DOMRect(window.innerWidth / 2, window.innerHeight / 3, 0, 0);
    }
    if (!node.textContent) {
      return node.getBoundingClientRect();
    }
    const words = document.createRange();
    words.selectNodeContents(node);
    return words.getBoundingClientRect();
  }

  private show_() {
    const shown = this.stack.on || this.stack.over;
    document.body.classList.toggle('playing', shown);
    if (shown && !this.drawing_) {
      this.drawing_ = true;
      this.last_ = performance.now();
      this.camera_ = 0;
      this.zoom_ = 1;
      requestAnimationFrame(at => this.frame_(at));
    }
  }

  private frame_(at: number) {
    if (!this.stack.on && !this.stack.over) {
      this.drawing_ = false;
      return;
    }
    let ms = Math.max(0, Math.min(50, at - this.last_));
    this.last_ = at;
    if (this.away_ && this.stack.on) {
      ms = 0;
    }
    this.fit_();
    for (; ms > 0; ms -= 8) {
      const part = Math.min(8, ms);
      this.stack.step(part);
      this.follow_(part);
    }
    this.draw_();
    requestAnimationFrame(next => this.frame_(next));
  }

  private fit_() {
    const wide = window.innerWidth;
    const high = window.innerHeight;
    const floor = high - Math.max(34, Math.min(76, high * 0.1));
    this.unit_ = Math.max(0.5, Math.min(2.5, floor / 260, wide / 320));
    this.wide_ = wide / this.unit_;
    this.high_ = high / this.unit_;
    this.floor_ = floor / this.unit_;
    const dots = window.devicePixelRatio;
    const [w, h] = [Math.round(wide * dots), Math.round(high * dots)];
    if (this.canvas_.width !== w || this.canvas_.height !== h) {
      this.canvas_.width = w;
      this.canvas_.height = h;
    }
    const scale = dots * this.unit_;
    this.pen_.setTransform(scale, 0, 0, scale, 0, 0);
  }

  /** The top of the tower stays in view; once it is over, all of it. */
  private follow_(ms: number) {
    const over = this.stack.over;
    const high = this.stack.slabs.length * ROW;
    const rows = Math.max(3, Math.floor((this.floor_ - 118) / ROW));
    const slow = 1 - Math.exp(-ms / 260);
    const camera = over ? 0 : Math.max(0, high - rows * ROW);
    const zoom = over ? Math.min(1, (this.floor_ - 84) / high) : 1;
    this.camera_ += (camera - this.camera_) *
        (over ? slow : 1 - Math.exp(-ms / 130));
    this.zoom_ += (zoom - this.zoom_) * slow;
  }

  private colour_(n: number, alpha = 1): string {
    const hue = 306 + 42 * Math.sin(n / 6 - 1.3);
    return this.dark_.matches ? `oklch(0.74 0.14 ${hue} / ${alpha})` :
                                `oklch(0.6 0.2 ${hue} / ${alpha})`;
  }

  private slab_(x: number, y: number, wide: number, n: number, alpha = 1) {
    const c = this.pen_;
    c.fillStyle = this.colour_(n, alpha);
    c.beginPath();
    c.roundRect(x - wide / 2, y, wide, TALL, Math.min(ROUND, wide / 2));
    c.fill();
  }

  /** Slab `n` on its way from the page's line to its place, the lowest first: they never cross. */
  private born_(n: number, x: number, y: number, wide: number) {
    const c = this.pen_;
    const grown = this.stack.grown;
    const part = Math.max(0, Math.min(1, (grown - n * 0.07) / 0.79));
    const eased = part < 0.5 ? 8 * part ** 4 : 1 - (2 - 2 * part) ** 4 / 2;
    const mix = (a: number, b: number) => a + (b - a) * eased;
    const box = this.from_[n]!;
    const unit = this.unit_;
    c.fillStyle = this.colour_(n, Math.min(1, grown * 7));
    c.beginPath();
    c.roundRect(
        mix(box.left / unit - this.wide_ / 2, x - wide / 2),
        mix(box.top / unit - this.floor_, y), mix(box.width / unit, wide),
        mix(box.height / unit, TALL),
        mix(Math.min(5, box.height / 4) / unit, ROUND));
    c.fill();
  }

  private draw_() {
    const c = this.pen_;
    const stack = this.stack;
    const next = stack.slabs.length;
    const row = (n: number) => -n * ROW - TALL;
    c.clearRect(0, 0, this.wide_, this.high_);
    c.save();
    c.translate(this.wide_ / 2, this.floor_);
    c.scale(this.zoom_, this.zoom_);
    // Its top never comes over the score.
    c.translate(
        0,
        Math.max(this.camera_, next * ROW - (this.floor_ - 82) / this.zoom_));
    const low = Math.max(0, Math.floor(this.camera_ / ROW) - 4);
    for (let n = low; n < next; n++) {
      const slab = stack.slabs[n]!;
      if (stack.grown < 1) {
        this.born_(n, slab.x, row(n), slab.wide);
      } else {
        const dip =
            n === next - 1 ? Math.sin(stack.landed * Math.PI) * 2.5 : 0;
        this.slab_(slab.x, row(n) + dip, slab.wide, n);
      }
    }
    for (const fall of stack.falls) {
      c.save();
      c.translate(fall.x, -fall.y - TALL / 2);
      c.rotate(fall.turn);
      this.slab_(0, -TALL / 2, fall.wide, fall.n, fall.alpha);
      c.restore();
    }
    if (stack.ring) {
      const {n, time} = stack.ring;
      const slab = stack.slabs[n]!;
      const out = 3 + (1 - (1 - time) ** 3) * 9;
      c.strokeStyle = this.colour_(n, (1 - time) * 0.7);
      c.lineWidth = 2;
      c.beginPath();
      c.roundRect(
          slab.x - slab.wide / 2 - out, row(n) - out, slab.wide + 2 * out,
          TALL + 2 * out, ROUND + out);
      c.stroke();
    }
    if (stack.on && stack.grown < 1) {
      this.born_(next, stack.x, row(next), stack.wide);
    } else if (stack.on) {
      this.slab_(stack.x, row(next), stack.wide, next);
    }
    c.restore();

    // Its foot melts into the page once there is more under it.
    if (this.camera_ > 1) {
      const melts = c.createLinearGradient(
          0, this.floor_ - 66, 0, this.floor_ + 8);
      melts.addColorStop(0, 'rgba(0, 0, 0, 0)');
      melts.addColorStop(
          1, `rgba(0, 0, 0, ${Math.min(1, this.camera_ / ROW)})`);
      c.globalCompositeOperation = 'destination-out';
      c.fillStyle = melts;
      c.fillRect(0, this.floor_ - 66, this.wide_, this.high_);
      c.globalCompositeOperation = 'source-over';
    }
    this.words_();
  }

  private words_() {
    const c = this.pen_;
    const look = getComputedStyle(document.body);
    const middle = this.wide_ / 2;
    c.globalAlpha = Math.max(0, this.stack.grown * 3 - 2);
    c.textAlign = 'center';
    c.textBaseline = 'top';
    c.fillStyle = look.getPropertyValue('--heading-color');
    c.font = `600 34px ${look.fontFamily}`;
    c.fillText(String(this.stack.score), middle, 14);
    if (this.stack.over) {
      c.fillStyle = look.getPropertyValue('--error-code-color');
      c.font = `500 13px ${look.fontFamily}`;
      const best = String(this.stack.best);
      const wide = c.measureText(best).width + 15;
      c.fillText(best, middle + 7.5, 52);
      this.cup_(middle - wide / 2, 52);
      c.textBaseline = 'bottom';
      c.font =
          `500 ${13 / Math.max(1, this.unit_ * 0.75)}px ${look.fontFamily}`;
      c.fillText(this.asks_, middle, this.high_ - 14 / this.unit_);
    }
    c.globalAlpha = 1;
  }

  /** Beside the best score. */
  private cup_(x: number, y: number) {
    const c = this.pen_;
    c.strokeStyle = c.fillStyle;
    c.lineWidth = 1.3;
    c.beginPath();
    c.roundRect(x + 2, y + 0.5, 7, 6.5, [0.5, 0.5, 3, 3]);
    c.rect(x + 4.8, y + 6.5, 1.4, 3.5);
    c.roundRect(x + 2.5, y + 9.5, 6, 1.5, 0.7);
    c.fill();
    c.beginPath();
    c.arc(x + 5.5, y + 2.8, 4.8, 0.1, Math.PI - 0.1);
    c.stroke();
  }
}
