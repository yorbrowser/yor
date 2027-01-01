<!-- A held download's Keep and Discard (DownloadHoldAnswersView), in the place of its ✕: each as wide as its word. -->
<script lang="ts">
  import type { Command, Download } from "./host";
  let { row, send, width = $bindable(0) }: { row: Download; send: (c: Command) => void; width?: number } = $props();
</script>

<div class="answers" bind:clientWidth={width}>
  {#each row.answers ?? [] as it (it.action)}
    <button aria-label={row.menu.flat().find((m) => m.action === it.action)?.title} onclick={() => send({ do: "downloadAct", title: it.action, url: row.id, n: row.hold })}>{it.title}</button>
  {/each}
</div>

<style>
  .answers { position: absolute; right: 5px; top: 50%; translate: 0 -50%; display: flex; gap: 4px; }
  button { flex: none; height: 24px; padding: 0 8px; border-radius: 6px; font-size: 12px; font-weight: 500; line-height: 24px; white-space: nowrap; color: var(--ink); background: var(--hover); transition: background-color 0.1s; }
  button:is(:hover, :active) { background: light-dark(rgb(0 0 0 / 0.13), rgb(255 255 255 / 0.13)); }
</style>
