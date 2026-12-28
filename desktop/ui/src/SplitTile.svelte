<!-- A split kept as a favorite: its tile is cut into a cell for each pane, with its page's icon, or is whole with an icon of its own
     [FavoriteTileView, FavoriteTileCells.count]. -->
<script lang="ts">
  import Favicon from "./Favicon.svelte";
  import { cells, cutMask } from "./favorites";
  import type { Row } from "./host";
  import SpaceIcon from "./SpaceIcon.svelte";
  /** `side`: an icon's in a tile. */
  let { row, side = 16 }: { row: Row; side?: number } = $props();
  const own = $derived(!!(row.split?.emoji || row.split?.symbol));
  let node = $state<HTMLElement>(), width = $state(0), height = $state(0);
  const vertical = $derived(!!row.split?.vertical), of = $derived(cells(vertical ? height : width, row.children.length));
  $effect(() => {
    const tile = node?.parentElement;
    if (!tile || own || !(width && height)) return;
    // What hangs over its corner is not cut off.
    [tile.style.maskImage, tile.style.maskClip] = [cutMask(of, vertical), "no-clip"];
    return () => { tile.style.maskImage = tile.style.maskClip = ""; };
  });
</script>

<span class="cells" data-icon="sidebar {row.id}" bind:this={node} bind:clientWidth={width} bind:clientHeight={height}>
  {#if own}<span class={["own", { faded: row.children.every((p) => p.faded) }]} style:font-size="{(side * 13) / 16}px"><SpaceIcon icon={{ emoji: row.split!.emoji ?? "", symbol: row.split!.symbol }} size={(side * 13) / 16} /></span>
  {:else}{#each row.children as pane, i (pane.id)}<span class={{ faded: pane.faded }} data-pane={pane.id} style={vertical ? `inset: ${of[i]![0]}px 0 auto; height: ${of[i]![1] - of[i]![0]}px` : `inset: 0 auto 0 ${of[i]![0]}px; width: ${of[i]![1] - of[i]![0]}px`}><Favicon url={pane.url} row={pane} /></span>{/each}{/if}
</span>

<style>
  .cells { position: absolute; inset: 0; }
  .cells > span { position: absolute; display: grid; place-items: center; }
  .cells > .own { inset: 0; }
  .faded { opacity: 0.5; }
</style>
