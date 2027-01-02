<script lang="ts">
  import { lookup, t } from "./l10n";
  // SpaceIconPicker.swift: a space's is 288 × 272 with eight 32 pt cells a row, any other 272 × 272 with cells of 31.
  import type { More } from "../icons";
  import type { Command, IconOf, Palette } from "./host";
  import Icon from "./Icon.svelte";
  import { colours, drawn, normalized } from "./picture";
  import { hand } from "./hand.svelte";
  import { fold, unfold } from "./motion";
  import SpaceIcon from "./SpaceIcon.svelte";
  import { folderSuggestions, found, more, search, suggestions, titleOf, type Scope } from "./symbols";
  import { all as everyEmoji, catalog as emoji, isShown, search as searchEmoji, tones } from "./emoji";

  let { id, icon, kind, group, replaces, palette, x, y, up, send, close }: { id: string; icon: IconOf; kind: "space" | "split" | "folder" | "tab"; /** A group's on cards, and what it shows [GroupLookPicker]. */ group?: "logo" | "folder" | "picked"; /** A folder's with More folder icons, and whether its icon takes its place [FolderIconPlacePicker]. */ replaces?: boolean; /** The window's, behind the picture shown Closed and Open. */ palette?: Palette; /** Where its arrow points. */ x: number; y: number; up: boolean; send: (c: Command) => void; close: () => void } = $props();
  const first = (() => icon)();
  const plain = $derived(kind === "folder" && replaces === undefined);
  let tab = $state((() => plain)() ? 1 : first.image ? 2 : first.symbol ? 1 : 0);
  const offered = (() => kind)() === "folder" ? folderSuggestions : suggestions;
  const pictures = $derived(kind !== "split" && kind !== "folder");
  let query = $state(""), symbolQuery = $state("");
  let all = $state.raw<More>();
  let scope = $state<Scope>("suggested");
  let failed = $state(false), over = $state(false);
  more().then((m) => {
    all = m;
    if (first.symbol && !offered.includes(first.symbol) && m.rows.some(([n]) => n === first.symbol)) scope = "all";
  });
  const emojis = $derived(query.trim() ? searchEmoji(query) : everyEmoji);
  /** The skin tones open under an emoji, `x` and `y` its cell's middle and foot in the window. */
  let strip = $state.raw<{ of: string; tones: string[]; x: number; y: number }>();
  $effect(() => { void tab; void query; strip = undefined; });
  /** An emoji that comes in skin tones opens them, any other is picked. */
  function pickEmoji(event: MouseEvent, entry: (typeof everyEmoji)[number]) {
    const offered = tones(entry), at = (event.currentTarget as HTMLElement).getBoundingClientRect();
    if (offered.length) strip = { of: entry[0], tones: offered, x: at.x + at.width / 2, y: at.bottom }; else pick({ emoji: entry[0] });
  }
  const symbols = $derived(all ? search(all, symbolQuery, scope, offered) : offered);
  const scopeIcon = $derived(scope === "suggested" ? "star" : all?.categories.find(([c]) => c === scope)?.[2] ?? "square.grid.2x2");
  const isSpace = $derived(kind === "space"), wide = $derived(isSpace ? 288 : 272), pitch = $derived(isSpace ? 32 : 31);
  const LEFT = $derived(Math.max(8, Math.min(x - wide / 2, innerWidth - wide - 8)));
  const empty = $derived(kind !== "tab" && !icon.emoji && !icon.symbol && !icon.image);

  /** A tab's is kept as a picture, whatever was picked (TabIconPicker). */
  async function pickForTab(icon: Partial<IconOf>) {
    const path = icon.image ?? (icon.symbol ? drawn({ glyph: found(await more(), icon.symbol) }) : icon.emoji ? drawn({ emoji: icon.emoji }) : undefined);
    send({ do: "setIcon", id, ...(path ? { path: await path, title: icon.image ? "image" : icon.symbol ? "symbol" : "emoji" } : {}) });
    close();
  }
  /** A space takes a clicked emoji or symbol at once and the picker stays, to try others (#2320). */
  function pick(icon: Partial<IconOf>, done = kind !== "space") {
    strip = undefined;
    if (kind === "tab") { pickForTab(icon); return; }
    if (kind === "folder" && icon.emoji) icon = { symbol: `emoji:${icon.emoji}` };
    send({ do: "setIcon", id, ...(icon.emoji ? { emoji: icon.emoji } : {}), ...(icon.symbol ? { title: icon.symbol } : {}), ...(icon.image ? { path: icon.image, on: icon.tinted } : {}) });
    if (done) close();
  }
  async function take(file?: File) {
    if (!file) return;
    const made = await normalized(file);
    failed = !made;
    if (made) pick({ image: made.png, tinted: colours(made.rgba) }, true);
  }
  function choose() {
    const field = Object.assign(document.createElement("input"), { type: "file", accept: "image/png,image/svg+xml,image/*", onchange: () => take(field.files?.[0]) });
    field.click();
  }
  /** The chosen one's row first, then what a category's button asks for. */
  let grid = $state<HTMLElement>();
  const show = (cell: Element | null | undefined, middle = false) => {
    if (cell && grid) grid.scrollTop = (cell as HTMLElement).offsetTop - grid.offsetTop - (middle ? (grid.clientHeight - pitch) / 2 : 0);
  };
  $effect(() => { void tab; if (grid) show(grid.querySelector(".current"), tab === 1); });
  $effect(() => { void symbolQuery; void scope; if (grid && (symbolQuery || scope !== "all")) grid.scrollTop = 0; });
  const focus = (node: HTMLElement): void => { node.focus(); };
  let gone = false;
  function key(e: KeyboardEvent) {
    if (gone || e.key !== "Escape" || e.isComposing || e.repeat) return;
    e.preventDefault();
    e.stopPropagation();
    if (strip) strip = undefined; else if (tab === 0 && query) query = ""; else if (tab === 1 && symbolQuery) symbolQuery = ""; else close();
  }
</script>

<svelte:window onkeydowncapture={key} />
<div class="veil" role="presentation" onpointerdown={(e) => { if (e.target === e.currentTarget) close(); }}>
  <div class={["popover", { up, space: isSpace, group: group || replaces !== undefined }]} role="dialog" aria-label={t("Space icon")} style:left="{LEFT}px" style:top={up ? undefined : `${y + 11}px`} style:bottom={up ? `${innerHeight - y + 11}px` : undefined} style:--arrow="{x - LEFT}px" style:transform-origin="{x - LEFT}px {up ? "calc(100% + 11px)" : "-11px"}" in:unfold|global out:fold|global={() => (gone = true)}>
    <div class="top">
      {#if plain}<b>{t("Icon")}</b>{:else}<div class="tabs kinds" role="radiogroup" aria-label={t("Kind")}>
        {#each pictures ? [t("Emoji"), t("Icon"), t("Image")] : [t("Emoji"), t("Icon")] as name, i (name)}<button role="radio" aria-checked={tab === i} onclick={() => (tab = i)}>{name}</button>{/each}
      </div>{/if}
      {#if !plain || icon.symbol || icon.emoji}<button class="bin" title={t("Remove Icon")} aria-label={t("Remove Icon")} disabled={empty} onclick={() => pick({}, true)}><Icon name="trash" size={14} /></button>{/if}
    </div>
    {#if tab === 0}
      <label class="search"><Icon name="search" size={13} /><input {@attach focus} bind:value={query} spellcheck="false" placeholder={t("Search")} aria-label={t("Search emoji")} />{#if query}<button class="wipe" aria-label={t("Clear")} onclick={(e) => { query = ""; e.currentTarget.parentElement?.querySelector("input")?.focus(); }}><Icon name="close" size={7} line={2.2} /></button>{/if}</label>
      <div class="grid emoji" bind:this={grid} onscroll={() => (strip = undefined)}>
        {#each emojis as entry (entry[0])}{const [e, name] = $derived(entry)}<button class={{ current: isShown(entry, icon.emoji) }} title={name} aria-label={name} data-emoji={e} onclick={(event) => pickEmoji(event, entry)}><span>{e}</span></button>{:else}<p>{t("No Emoji")}</p>{/each}
      </div>
      <div class="bar">
        {#each emoji as c (c.id)}<button aria-label={c.id} onclick={() => { query = ""; queueMicrotask(() => show(grid?.querySelector(`[data-emoji="${c.entries[0]![0]}"]`))); }}><svg width="15" height="15" viewBox={c.glyph[0]} fill="currentColor" aria-hidden="true">{@html c.glyph[1]}</svg></button>{/each}
      </div>
    {:else if tab === 1}
      <div class="find">
        <label class="search"><Icon name="search" size={13} /><input {@attach focus} bind:value={symbolQuery} spellcheck="false" placeholder={t("Search")} aria-label={t("Search icons")}
          onkeydown={(e) => { if (e.key === "Enter" && !e.isComposing && symbolQuery.trim() && symbols[0]) pick({ symbol: symbols[0] }, true); }} />{#if symbolQuery}<button class="wipe" aria-label={t("Clear")} onclick={(e) => { symbolQuery = ""; e.currentTarget.parentElement?.querySelector("input")?.focus(); }}><Icon name="close" size={7} line={2.2} /></button>{/if}</label>
        <span class="scope"><SpaceIcon icon={{ emoji: "", symbol: scopeIcon }} size={13} /><select title={t("Symbol Category")} aria-label={t("Symbol Category")} bind:value={scope}>
          <option value="suggested">{t("Suggested")}</option><option value="all">{t("All Symbols")}</option><hr />
          {#each all?.categories ?? [] as [c, title] (c)}<option value={c}>{lookup(title)}</option>{/each}
        </select></span>
      </div>
      <div class="grid symbols" bind:this={grid}>
        {#each symbols as name (name)}<button class={{ current: name === icon.symbol }} title={titleOf(name)} aria-label={titleOf(name)} onclick={() => pick({ symbol: name })}><span><SpaceIcon icon={{ emoji: "", symbol: name }} size={13.5} /></span></button>
        {:else}<p>{t("No Symbols")}</p>{/each}
      </div>
    {:else}
      <div class="image">
        <button class={["drop", { over, empty: !icon.image, stage: isSpace && icon.image }]} title={icon.image ? t("Click or drop a PNG or SVG to replace") : undefined} aria-label={icon.image ? t("Image preview. Click to replace.") : t("Choose or drop an image")} style:color={icon.image && palette?.ink}
          onclick={choose} ondragover={(e) => { e.preventDefault(); over = true; }} ondragleave={() => (over = false)} ondrop={(e) => { e.preventDefault(); over = false; take(e.dataTransfer?.files[0]); }}>
          {#if !icon.image}<span class="photo"><svg class="photo" width="22" height="19" viewBox="0 0 30 26" fill="none" stroke="currentColor" stroke-width="1.600" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M16.500 20.500H5A3 3 0 0 1 2 17.500V6A3 3 0 0 1 5 3h17a3 3 0 0 1 3 3v7.500M2.200 17.300l5.600-5.500 5 4.900 3.500-3.400 2 1.900" /><circle cx="18.700" cy="8" r="1.700" /><circle cx="23.500" cy="19.500" r="5" /><path d="M23.500 17.200v4.600M21.200 19.500h4.600" /></svg></span><b>{over ? t("Drop to use as icon") : t("Drop a PNG or SVG")}</b><small>{t("or click to choose a file")}</small>
          {:else}{#if palette}<i class="ground" style:background={palette.ground}></i>{/if}
            {#if isSpace}{#each [false, true] as open (open)}<span class={["side", { open }]}><em><SpaceIcon {icon} size={21} picture={26} even={hand.even ? 26 : undefined} foot={{ open, dark: palette?.dark ?? matchMedia("(prefers-color-scheme: dark)").matches }} /></em>{open ? lookup("Open state", "Open") : t("Closed")}</span>{/each}
            {:else}<SpaceIcon {icon} size={51.2} />{/if}
            {#if over}<span class="replaces">{t("Drop to replace")}</span>{/if}{/if}
        </button>
        {#if icon.image}<button class="choose" aria-label={t("Choose Another Image")} onclick={choose}>{t("Choose Another…")}</button>{/if}
        {#if failed}<p class="failed">{t("That file isn't a picture Cra can read.")}</p>{/if}
      </div>
    {/if}
    {#if group}<div class="look"><div class="tabs" role="radiogroup" aria-label={t("Icon")}>
      {#each [["logo", t("Tab's Logo")], ["folder", t("Folder")]] as [look, name] (look)}<button role="radio" aria-checked={group === look} onclick={() => { send({ do: "setIcon", id, title: look }); close(); }}>{name}</button>{/each}
    </div></div>
    {:else if replaces !== undefined}<div class="look"><div class="tabs" role="radiogroup" aria-label={t("Icon")}>
      {#each [[false, t("Inside Folder")], [true, t("Replace Folder")]] as const as [on, name] (name)}<button role="radio" aria-checked={replaces === on} onclick={() => send({ do: "tintIcon", id, on })}>{name}</button>{/each}
    </div></div>{/if}
  </div>
  {#if strip}<div class="tones" role="group" aria-label={everyEmoji.find(([e]) => e === strip!.of)?.[1]} style:left="{Math.max(8, Math.min(strip.x - 99, innerWidth - 206))}px" style:top="{strip.y + 8}px" style:--arrow="{strip.x - Math.max(8, Math.min(strip.x - 99, innerWidth - 206))}px" style:transform-origin="var(--arrow) -8px" in:unfold|global out:fold|global>
    {#each strip.tones as tone (tone)}<button class={{ current: tone === icon.emoji }} aria-label={tone} onclick={() => pick({ emoji: tone })}><span>{tone}</span></button>{/each}
  </div>{/if}
</div>

<style>
  .veil { position: absolute; inset: 0; z-index: 5; }
  .popover { --body: light-dark(#f3f3f3, #2c2c2e); --edge: light-dark(rgb(0 0 0 / 0.18), rgb(255 255 255 / 0.2)); --soft: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.55)); --fill: light-dark(#000, #fff);
    position: absolute; display: flex; flex-direction: column; width: 272px; --cell: 31px; --inset: 12px; --bar: 11px; --top: 12px; height: 272px; border-radius: 12px; font-size: 13px; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85)); background: var(--body);
    filter: drop-shadow(0 0 0.5px var(--edge)) drop-shadow(0 6px 14px rgb(0 0 0 / 0.25)); }
  .popover.space { width: 288px; --cell: 32px; --inset: 16px; --bar: 14px; --top: 14px; }
  .popover.group { height: 312px; }
  .look { display: grid; place-items: center; box-sizing: border-box; flex: none; height: 40px; border-top: 1px solid color-mix(in srgb, var(--fill) 10%, transparent); }
  .look .tabs { width: 220px; }
  .popover::before { content: ""; position: absolute; left: calc(var(--arrow) - 11px); bottom: 100%; width: 22px; height: 11px; background: var(--body); clip-path: polygon(50% 0, 100% 100%, 0 100%); }
  .popover.up::before { bottom: auto; top: 100%; rotate: 180deg; }
  .top { display: flex; justify-content: center; align-items: center; gap: 8px; flex: none; min-height: 28px; padding: var(--top) var(--bar) 0; }
  /* [IconPickerTabBar] Capsules in a capsule. */
  .tabs.kinds { flex: 1; gap: 2px; box-sizing: border-box; height: 28px; padding: 3px; border-radius: 14px; background: color-mix(in srgb, var(--fill) 7%, transparent); }
  .kinds button { height: 22px; padding: 0 6px; border-radius: 11px; font-size: 12px; font-weight: 500; color: color-mix(in srgb, var(--fill) 54%, transparent); white-space: nowrap; transition: background 0.12s ease-out, color 0.12s ease-out; }
  .kinds button:hover { color: color-mix(in srgb, var(--fill) 80%, transparent); background: color-mix(in srgb, var(--fill) 6%, transparent); }
  .tabs.kinds [aria-checked=true] { font-weight: 600; color: color-mix(in srgb, var(--fill) 94%, transparent); background: color-mix(in srgb, var(--fill) 15%, transparent); box-shadow: inset 0 0 0 0.5px color-mix(in srgb, var(--fill) 10%, transparent); }
  .tabs { display: flex; padding: 1px; border-radius: 6px; background: color-mix(in srgb, var(--fill) 8%, transparent); }
  .tabs button { flex: 1; height: 20px; border-radius: 5px; text-align: center; }
  .tabs [aria-checked=true] { background: light-dark(#fff, rgb(255 255 255 / 0.25)); box-shadow: 0 1px 1px rgb(0 0 0 / 0.12); }
  .bin { display: grid; place-items: center; flex: none; width: 28px; height: 28px; border-radius: 7px; color: color-mix(in srgb, var(--fill) 56%, transparent); background: color-mix(in srgb, var(--fill) 7%, transparent); transition: background 0.12s ease-out, color 0.12s ease-out; }
  .bin:hover { color: color-mix(in srgb, var(--fill) 92%, transparent); background: color-mix(in srgb, var(--fill) 14%, transparent); }
  .bin:disabled { color: color-mix(in srgb, var(--fill) 22%, transparent); background: color-mix(in srgb, var(--fill) 4%, transparent); }
  .search { display: flex; align-items: center; gap: 6px; flex: 1; min-width: 0; box-sizing: border-box; height: 28px; padding: 0 9px; border-radius: 9px; color: color-mix(in srgb, var(--fill) 44%, transparent); background: color-mix(in srgb, var(--fill) 7%, transparent); box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--fill) 7%, transparent); transition: background 0.12s ease-out, box-shadow 0.12s ease-out; }
  .popover > .search { flex: none; margin: 10px var(--bar) 0; }
  .search:focus-within { color: color-mix(in srgb, var(--fill) 72%, transparent); background: color-mix(in srgb, var(--fill) 11%, transparent); box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--fill) 26%, transparent); }
  .wipe { display: grid; place-items: center; flex: none; width: 13px; height: 13px; border-radius: 50%; color: var(--body); background: color-mix(in srgb, var(--fill) 45%, transparent); }
  input:not([type]) { flex: 1; min-width: 0; border: 0; outline: 0; background: none; color: var(--fill); font: 13px var(--font); user-select: text; }
  .find { display: flex; align-items: center; gap: 6px; margin: 10px var(--bar) 0; }
  .scope { position: relative; display: grid; place-items: center; flex: none; width: 28px; height: 28px; border-radius: 9px; color: color-mix(in srgb, var(--fill) 56%, transparent); background: color-mix(in srgb, var(--fill) 7%, transparent); box-shadow: inset 0 0 0 1px color-mix(in srgb, var(--fill) 7%, transparent); }
  .scope:hover, .scope:focus-within { color: color-mix(in srgb, var(--fill) 90%, transparent); background: color-mix(in srgb, var(--fill) 14%, transparent); }
  select { position: absolute; inset: 0; width: 100%; opacity: 0; font: 13px var(--font); }
  option { color: light-dark(#000, #fff); background: light-dark(#fff, #333); }
  .grid { display: grid; grid-template-columns: repeat(8, var(--cell)); align-content: start; flex: 1; min-height: 0; overflow-y: auto; padding: 6px var(--inset); margin-top: 4px; scrollbar-width: none; }
  .symbols { margin-top: 0; padding-block: 8px 10px; }
  .grid button { display: grid; place-items: center; width: var(--cell); height: var(--cell); content-visibility: auto; }
  .symbols button { color: color-mix(in srgb, var(--fill) 78%, transparent); }
  .symbols button:hover, .symbols .current { color: color-mix(in srgb, var(--fill) 94%, transparent); }
  .grid span { display: grid; place-items: center; width: calc(var(--cell) - 3px); height: calc(var(--cell) - 3px); border-radius: 6px; }
  .emoji span { font-size: 20px; line-height: 1; }
  .grid button:hover span { background: color-mix(in srgb, var(--fill) 9%, transparent); }
  .grid .current span, .grid .current:hover span { background: color-mix(in srgb, var(--fill) 17%, transparent); }
  .grid p { grid-column: 1 / -1; margin: 60px 0; text-align: center; color: var(--soft); }
  /* [EmojiToneStrip] 198 × 37, six cells 32 wide, in a popover under the emoji. */
  .tones { --body: light-dark(#f3f3f3, #2c2c2e); --edge: light-dark(rgb(0 0 0 / 0.18), rgb(255 255 255 / 0.2)); --fill: light-dark(#000, #fff); position: absolute; display: flex; box-sizing: border-box; width: 198px; height: 37px; padding: 0 3px; border-radius: 10px; background: var(--body);
    filter: drop-shadow(0 0 0.5px var(--edge)) drop-shadow(0 4px 10px rgb(0 0 0 / 0.25)); }
  .tones::before { content: ""; position: absolute; left: calc(var(--arrow) - 8px); bottom: 100%; width: 16px; height: 8px; background: var(--body); clip-path: polygon(50% 0, 100% 100%, 0 100%); }
  .tones button { display: grid; place-items: center; width: 32px; height: 37px; }
  .tones span { display: grid; place-items: center; width: 27.5px; height: 27.5px; border-radius: 5px; font-size: 21px; line-height: 1; }
  .tones button:hover span { background: color-mix(in srgb, var(--fill) 8%, transparent); }
  .tones .current span, .tones .current:hover span { background: color-mix(in srgb, var(--fill) 16%, transparent); }
  .bar { display: flex; flex: none; margin: 0 var(--bar); padding: 4px 0; border-top: 0.5px solid color-mix(in srgb, var(--fill) 10%, transparent); }
  .bar button { position: relative; display: grid; place-items: center; flex: 1; height: 28px; color: color-mix(in srgb, var(--fill) 48%, transparent); }
  .bar button:hover { color: color-mix(in srgb, var(--fill) 90%, transparent); }
  .bar button:hover::before { content: ""; position: absolute; inset: 2px; border-radius: 6px; background: color-mix(in srgb, var(--fill) 10%, transparent); }
  /* [SpaceImageTab] */
  .image { display: flex; flex-direction: column; align-items: center; gap: 12px; flex: 1; min-height: 0; padding: var(--top) var(--bar); }
  .drop { position: relative; display: flex; flex-direction: column; align-items: center; justify-content: center; flex: 1; align-self: stretch; overflow: hidden; border-radius: 10px; background: color-mix(in srgb, var(--fill) 5%, transparent); box-shadow: inset 0 0 0 0.75px color-mix(in srgb, currentColor 14%, transparent); }
  .drop:hover { box-shadow: inset 0 0 0 0.75px color-mix(in srgb, currentColor 24%, transparent); }
  .drop.empty { border: 1px dashed color-mix(in srgb, var(--fill) 20%, transparent); box-shadow: none; background: radial-gradient(circle at center, color-mix(in srgb, var(--fill) 11%, transparent) 0.5px, transparent 0.7px) 3px 3px / 6px 6px, color-mix(in srgb, var(--fill) 4%, transparent); }
  .drop.empty:hover { border-color: color-mix(in srgb, var(--fill) 34%, transparent); }
  .drop.over { scale: 1.015; }
  .drop.empty.over { border: 1.5px dashed color-mix(in srgb, var(--fill) 65%, transparent); }
  .drop.stage { flex-direction: row; }
  .ground { position: absolute; inset: 0; }
  .photo { display: grid; place-items: center; width: 44px; height: 44px; margin-bottom: 8px; border-radius: 50%; color: color-mix(in srgb, var(--fill) 72%, transparent); background: color-mix(in srgb, var(--fill) 8%, transparent); }
  .drop b { font-size: 12.5px; font-weight: 500; }
  .drop small { margin-top: 3px; font-size: 11px; color: color-mix(in srgb, var(--fill) 46%, transparent); }
  .side { position: relative; display: flex; flex-direction: column; align-items: center; gap: 12px; flex: 1; font-size: 10.5px; font-weight: 500; color: color-mix(in srgb, currentColor 54%, transparent); }
  .side.open { font-weight: 600; color: color-mix(in srgb, currentColor 86%, transparent); }
  .side.open::before { content: ""; position: absolute; left: 0; top: 50%; width: 0.5px; height: 56px; margin-top: -28px; background: color-mix(in srgb, currentColor 14%, transparent); }
  .side em { display: grid; place-items: center; width: 32px; height: 32px; color: var(--ink); opacity: 0.45; }
  .side.open em { opacity: 1; }
  .replaces { position: absolute; inset: 0; display: grid; place-items: center; font-size: 12px; font-weight: 500; color: var(--fill); background: color-mix(in srgb, var(--body) 85%, transparent); }
  .choose { flex: none; align-self: stretch; height: 30px; border-radius: 15px; font-size: 12px; font-weight: 500; text-align: center; color: color-mix(in srgb, var(--fill) 72%, transparent); background: color-mix(in srgb, var(--fill) 8%, transparent); box-shadow: inset 0 0 0 0.5px color-mix(in srgb, var(--fill) 7%, transparent); }
  .choose:hover { color: color-mix(in srgb, var(--fill) 92%, transparent); background: color-mix(in srgb, var(--fill) 14%, transparent); }
  .image p { margin: 0; font-size: 11px; text-align: center; }
  .image .failed { color: light-dark(#ff3b30, #ff453a); }
</style>
