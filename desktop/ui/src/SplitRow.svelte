<script lang="ts">
  import { t } from "./l10n";
  // SplitRowView: a split's panes side by side in one row, or its own name.
  import Favicon from "./Favicon.svelte";
  import type { Command, Row } from "./host";
  import { altOnly, hand, held, joinsSplit } from "./hand.svelte";
  import { tip } from "./hangs";
  import CloseMark from "./CloseMark.svelte";
  import { bounce } from "./motion";
  import Rename from "./Rename.svelte";
  import SpaceIcon from "./SpaceIcon.svelte";

  let { row, selected, pinned, renaming, send }: { row: Row; selected?: string; pinned: boolean; renaming?: string; send: (c: Command) => void } = $props();
  const panes = $derived(row.children);
  const open = $derived(panes.some((p) => p.id === selected));
  const named = $derived(row.split!.named || renaming === row.id);
  // SidebarClose.split: an open Today split has an ✕ on every pane, any other one button for all of it.
  const perPane = $derived(open && !pinned && !named);
  const keeps = $derived(pinned && open);
  /** Alt over a pane's ✕ takes it out of the split [SidebarSymbols.separateFromSplit]. */
  let alt = $state(false);
  const keyed = (e: KeyboardEvent | PointerEvent) => { alt = e.altKey; };
  /** Alt on it puts the open tab on its left [SplitRowView.updateSplitButton]. */
  const joins = $derived(joinsSplit(row, open, pinned));
  const joining = $derived(joins && held.alt);
  let went = false;
  /** Alt on a pane's name: out of the open split, or the open tab joins it [SplitRowView.clickPane]. */
  function picks(e: MouseEvent, pane: Row) {
    const split = altOnly(e) && (perPane ? "separate" : joins ? "joinSplit" : undefined);
    send(split ? { do: "act", id: pane.id, title: split } : { do: "selectTab", id: pane.id });
  }
  function closes(e: MouseEvent) {
    if (altOnly(e) && joins) return send({ do: "act", id: row.split!.last ?? panes[0]!.id, title: "joinSplit" });
    // Alt let go during the press never turns it into a close.
    if (went) return;
    if (keeps) bounce((e.currentTarget as HTMLElement).closest<HTMLElement>(".row")!);
    send({ do: "act", id: row.id, title: keeps ? "close" : "archive" });
  }
</script>

<svelte:window onkeydown={(e) => { if (perPane) keyed(e); }} onkeyup={(e) => { if (perPane) keyed(e); }} onblur={() => (alt = false)} />

<div class={["split", { open }]} role="presentation" onpointermove={keyed}>
  {#if named}
    <button class={["named", { faded: row.faded }]} {@attach tip(() => ({ text: renaming === row.id ? "" : row.title, at: "pointer" }))} aria-current={open ? "page" : undefined} onclick={() => send({ do: "selectTab", id: row.split!.last ?? panes[0]!.id })}>
      {#if row.split!.emoji || row.split!.symbol}<span class="emoji" data-icon="sidebar {row.id}"><SpaceIcon icon={{ emoji: row.split!.emoji ?? "", symbol: row.split!.symbol }} size={13} /></span>{:else}<span class="count" data-icon="sidebar {row.id}">{panes.length}</span>{/if}
      {#if renaming === row.id}<Rename id={row.id} title={row.title} {send} />{:else}<span class="title">{row.title}</span>{/if}
    </button>
  {:else}
    {#each panes as pane, i (pane.id)}
      <div class={["cell", { shared: pane.shared, faded: pane.faded }]} role="presentation" data-icon={i ? undefined : `sidebar ${row.id}`}>
        {#if i && !open}<i></i>{/if}
        <button class="open" {@attach tip(() => ({ text: pane.title, at: "pointer" }))} aria-current={pane.id === selected ? "page" : undefined} onclick={(e) => picks(e, pane)}
          onauxclick={(e) => { if (e.button === 1) send({ do: "act", id: pane.id, title: "middleClick" }); }}><Favicon url={pane.url} row={pane} /><span class="title">{pane.title}</span></button>
        {#if pane.instead && !pane.shared}<button class="close instead presses" aria-label={`${t("Share this tab instead")}: ${pane.title}`} {@attach tip(() => ({ text: t("Share this tab instead") }))} onclick={() => send({ do: "shareInstead", id: pane.id })}><svg width="16" height="14" viewBox="0 0 16 14" fill="currentColor" aria-hidden="true"><path fill-rule="evenodd" d="M2.500 0h11A2.500 2.500 0 0 1 16 2.500V6h-1.300V2.500c0-.7-.5-1.200-1.200-1.200h-11c-.7 0-1.200.5-1.200 1.200v6c0 .7.500 1.200 1.200 1.200H7V11H2.500A2.500 2.500 0 0 1 0 8.500v-6A2.500 2.500 0 0 1 2.500 0ZM2.500 3.200c0-.4.300-.7.700-.7h9.600c.4 0 .7.300.7.700V6A3 3 0 0 0 9 8.500H3.200a.7.700 0 0 1-.7-.7Z" /><circle cx="11.700" cy="8.300" r="1.900" /><path d="M8 13.300c0-1.500 1.600-2.500 3.700-2.500s3.700 1 3.700 2.500c0 .4-.3.700-.7.700h-6c-.4 0-.7-.3-.7-.7Z" /></svg></button>{/if}
        {#if perPane}<button class="close presses" aria-label={t("Close %@", pane.title)} {@attach tip(() => ({ text: alt ? t("Separate from Split View") : t("Archive this item") }))} onclick={(e) => send(e.altKey ? { do: "act", id: pane.id, title: "separate" } : { do: "closeTab", id: pane.id })}><CloseMark split={alt ? "separate" : undefined} /></button>{/if}
      </div>
    {/each}
  {/if}
  {#if !perPane && renaming !== row.id}<button class="close row presses" aria-label={keeps ? t("Close and Keep Pinned") : t("Archive %@", row.title)} {@attach tip(() => ({ text: joining ? t("Open in Split View") : keeps ? t("Close this item") : t("Archive this item"), keys: open ? hand.closeKeys : undefined }))} onmousedown={() => (went = joining)} onclick={closes}><CloseMark minus={keeps} split={joining ? "join" : undefined} /></button>{/if}
</div>

<style>
  /* [SplitRowView.layout] The row's button takes the end of the last pane; the others stay as they are. */
  .split { position: relative; display: grid; grid-auto-flow: column; grid-auto-columns: minmax(0, 1fr); gap: 4px; flex: 1; min-width: 0; height: 100%; padding: 0 4px; }
  .split:is(:hover, :has(> .close:focus-visible)) > :has(+ .close) { margin-right: 31px; }
  .cell { position: relative; display: flex; align-items: center; min-width: 0; margin: 4px 0; border-radius: round(8 * var(--cornerUnit), 1px); }
  /* [TabSharing] */
  .shared::after { content: ""; position: absolute; inset: 0; border: 2px solid light-dark(#ffcc00, #ffd60a); border-radius: inherit; pointer-events: none; }
  .open .cell { background: light-dark(rgb(0 0 0 / 0.07), rgb(255 255 255 / 0.07)); }
  .cell .open { display: flex; align-items: center; gap: 11px; flex: 1; min-width: 0; height: 100%; padding: 0 6px; }
  i { position: absolute; left: -2.5px; top: calc(50% - var(--favicon) / 2); width: 1px; height: var(--favicon); background: var(--separator); }
  .title { flex: 1; min-width: 0; overflow: hidden; white-space: nowrap; text-align: left; text-overflow: ellipsis; }
  /* [UnloadedTabFade] The icon and the title, not the ✕. */
  .faded > .open > :global(*), .named.faded > :global(*) { opacity: 0.5; }
  .close { display: none; place-items: center; flex: none; width: 24px; height: 24px; margin-right: 2px; border-radius: round(6 * var(--cornerUnit), 1px); color: var(--rowClose); --hoverFade: 0.1s; }
  .close.row { position: absolute; right: 6px; top: calc(50% - 12px); margin: 0; }
  /* [SplitRowView.refreshButtons] The panes show theirs together. */
  .split:hover .close:not(.instead), .cell:hover .close, .close:focus-visible { display: grid; }
  .named { display: flex; align-items: center; gap: 11px; min-width: 0; padding-left: 6px; }
  .count, .emoji { display: grid; place-items: center; flex: none; width: var(--favicon); height: var(--favicon); font-size: 14px; }
  .count { border-radius: 3.5px; background: var(--badge); font-size: 10px; font-weight: 700; }
</style>
