<!-- Yor Max's answer over the page (AskOnPageCard.swift): what was asked, in the space's colour, what the model wrote, its quotes, and a
     field to go on. All of a model's words are drawn as text, never as markup, and no address in them opens. -->
<script lang="ts">
  import { onMount, tick, untrack } from "svelte";
  import type { Attachment } from "svelte/attachments";
  import type { Command, MaxCard, MaxTurn } from "./host";
  import { t } from "./l10n";

  let { card, at, cover, send }: { card: MaxCard; at: { x: number; y: number; w: number; h: number }; cover: (...moves: unknown[]) => Attachment<HTMLElement>; send: (c: Command) => void } = $props();
  const act = (title: string, more: { n?: number; x?: number; text?: string; on?: boolean } = {}) => send({ do: "max", title, ...more });
  const inset = 12, width = $derived(Math.max(0, Math.min(400, at.w - 2 * inset)));
  let typed = $state(""), strong = $state(untrack(() => !!card.strong)), field = $state<HTMLInputElement>(), list = $state<HTMLElement>(), closes = $state<HTMLElement>(), high = $state(0);
  onMount(() => (field ?? closes)?.focus());
  // A new question is brought to the top, and an answer doesn't move what is read.
  const last = $derived(card.turns.at(-1)?.n);
  $effect(() => { if (last !== undefined) void tick().then(() => { const row = list?.querySelector<HTMLElement>(`[data-turn="${last}"]`); if (row && list) list.scrollTop = row.offsetTop - 14; }); });
  function ask() {
    const text = typed.trim();
    if (!text || card.busy) return;
    act("ask", { text, on: strong });
    typed = "";
  }
  function key(e: KeyboardEvent) {
    if (e.key !== "Escape" || e.isComposing) return;
    e.preventDefault();
    e.stopPropagation();
    act("close");
  }
  const parts = (turn: MaxTurn) => { const [from, n] = turn.bold ?? [0, 0]; return [turn.text.slice(0, from), turn.text.slice(from!, from! + n!), turn.text.slice(from! + n!)]; };
</script>

<div class="card" role="dialog" tabindex="-1" aria-label={card.title} style:left="{at.x + at.w - width - inset}px" style:top="{at.y + inset}px" style:width="{width}px" style:max-height="{Math.max(0, at.h - 2 * inset)}px"
  style:--pale={card.tone[0]} style:--dark={card.tone[1]} onkeydown={key} bind:clientHeight={high} {@attach cover(at.x, at.y, at.w, at.h, high)}>
  <header><b>{card.title}</b><small>{card.by}</small><button bind:this={closes} class="close" aria-label={t("Close")} onclick={() => act("close")}><svg width="10" height="10" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" aria-hidden="true"><path d="M1.500 1.500l7 7M8.500 1.500l-7 7" /></svg></button></header>
  {#if card.turns.length}
    <div class="turns" bind:this={list} aria-live="polite" aria-busy={card.busy}>
      {#each card.turns as turn (turn.n)}
        <article data-turn={turn.n}>
          {#if turn.question}<h2>{turn.question}</h2>{/if}
          {#if turn.note}<p class="note">{turn.note}</p>{/if}
          {#each turn.quotes as quote, x (x)}
            <blockquote>{quote.text}
              {#if quote.state === "missing"}<strong class="missing">{t("Quote not found. Make sure it’s accurate!")}</strong>
              {:else if quote.state === "verified" && !turn.busy}<button onclick={() => act("quote", { n: turn.n, x })}>{quote.site ? t("Find on %@", quote.site) : t("Find on Page")} <i>→</i></button>{/if}</blockquote>
          {/each}
          {#if turn.text}<p class="text">{parts(turn)[0]}{#if turn.bold}<b>{parts(turn)[1]}</b>{/if}{parts(turn)[2]}</p>
          {:else if turn.busy}<p class="waits" role="status" aria-label={t("Loading Content")}><i></i><i></i></p>{/if}
          {#if turn.table}<table><thead><tr><th></th><th>{turn.table.left}</th><th>{turn.table.right}</th></tr></thead><tbody>{#each turn.table.rows as [name, left, right], i (i)}<tr><th>{name}</th><td>{left}</td><td>{right}</td></tr>{/each}</tbody></table>{/if}
          {#if turn.steps.length}<div class="steps">{#each turn.steps as step, x (x)}<button onclick={() => act("step", { n: turn.n, x })}><b>{step.title}</b><small>{step.why}</small></button>{/each}</div>{/if}
          {#if turn.sources.length}<div class="sources"><small>{t("Sources")}</small>{#each turn.sources as source, x (x)}<button onclick={(e) => act("source", { n: turn.n, x, ...(e.ctrlKey ? { on: true } : {}) })}><b>{source.title}</b><small>{source.site}</small></button>{/each}</div>{/if}
          {#if turn.problem}<p class="problem" role="alert">{turn.problem}</p>{/if}
          {#if !turn.busy}<footer>
            {#if turn.settings}<button onclick={() => act("settings")}>{t("Settings…")}</button>{/if}
            {#if turn.again && turn.n === last}<button onclick={() => act("again")}>{t("Try Again")}</button>{/if}
            {#if turn.opens}<button class="opens" onclick={() => act("openAll", { n: turn.n })}>{turn.opens}</button>{/if}
            {#if turn.text}<button onclick={() => act("copy", { n: turn.n })}>{t("Copy")}</button>{/if}</footer>{/if}
        </article>
      {/each}
    </div>
  {/if}
  {#if card.suggestion && !card.busy}<button class="suggestion" onclick={() => act("ask", { text: card.suggestion!, on: strong })}>{card.suggestion}</button>{/if}
  {#if card.placeholder !== undefined}
    <form onsubmit={(e) => { e.preventDefault(); ask(); }}>
      <input bind:this={field} bind:value={typed} placeholder={card.placeholder} aria-label={card.placeholder} spellcheck="false" autocomplete="off" />
      {#if card.busy}<button type="button" class="ask" onclick={() => act("stop")}>{t("Stop")}</button>{:else}<button class="ask" disabled={!typed.trim()}>{t("Ask")}</button>{/if}
    </form>
    {#if card.strong !== undefined}<label><input type="checkbox" bind:checked={strong} />{t("Use the stronger model")}</label>{/if}
  {:else if card.busy}<form><span></span><button type="button" class="ask" onclick={() => act("stop")}>{t("Stop")}</button></form>{/if}
</div>

<style>
  .card { position: absolute; z-index: 4; box-sizing: border-box; display: flex; flex-direction: column; overflow: hidden; border-radius: 10px; outline: 0; font-size: 13px; color: light-dark(rgb(0 0 0 / 0.85), rgb(255 255 255 / 0.85));
    --tone: light-dark(var(--pale), var(--dark)); background: light-dark(rgb(251 251 251 / 0.97), rgb(41 41 41 / 0.96)); box-shadow: 0 0 0 0.5px light-dark(rgb(0 0 0 / 0.12), rgb(255 255 255 / 0.16)), 0 6px 24px rgb(0 0 0 / 0.26); }
  header { flex: none; display: flex; align-items: baseline; gap: 7px; padding: 10px 9px 4px 18px; font-size: 11px; }
  header b { overflow: hidden; text-overflow: ellipsis; white-space: nowrap; }
  small { color: light-dark(rgb(0 0 0 / 0.5), rgb(255 255 255 / 0.5)); font-size: 11px; }
  .close { display: grid; flex: none; place-items: center; align-self: center; width: 22px; height: 22px; margin-left: auto; border-radius: 6px; opacity: 0.55; }
  .close:hover { opacity: 1; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.1)); }
  .turns { position: relative; flex: 0 1 auto; min-height: 0; max-height: 450px; overflow-y: auto; scrollbar-width: thin; padding: 6px 18px 12px; user-select: text; line-height: 1.38; }
  article { display: flex; flex-direction: column; gap: 12px; }
  article + article { margin-top: 18px; }
  h2 { margin: 0; font-size: 13px; font-weight: 700; color: var(--tone); overflow-wrap: anywhere; }
  p { margin: 0; }
  .text { white-space: pre-wrap; overflow-wrap: anywhere; }
  .note { font-size: 11px; font-weight: 700; opacity: 0.55; }
  .problem { opacity: 0.65; }
  blockquote { margin: 0; padding-left: 10px; border-left: 2px solid light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.14)); overflow-wrap: anywhere; }
  blockquote button, .missing { display: block; margin-top: 4px; font-size: 11px; font-weight: 700; }
  blockquote button { opacity: 0.55; }
  blockquote button:hover { opacity: 0.9; }
  blockquote i { display: inline-block; font-style: normal; transition: translate 0.2s; }
  blockquote button:hover i { translate: 4px 0; }
  .missing { color: light-dark(#ff3b30, #ff453a); }
  .waits i { display: block; width: 75%; height: 11px; margin-bottom: 7px; border-radius: 4px; background: currentColor; opacity: 0.14; animation: wait 0.8s infinite alternate ease-in-out; }
  .waits i + i { width: 45%; }
  @keyframes wait { to { opacity: 0.05; } }
  table { border-collapse: collapse; font-size: 12px; }
  th, td { padding: 5px 6px; border-top: 1px solid light-dark(rgb(0 0 0 / 0.1), rgb(255 255 255 / 0.12)); text-align: left; vertical-align: top; font-weight: 400; overflow-wrap: anywhere; }
  thead th { border: 0; font-weight: 700; }
  tbody th { opacity: 0.6; }
  .steps, .sources { display: flex; flex-direction: column; gap: 4px; }
  .steps button, .sources button { padding: 6px 8px; border-radius: 6px; text-align: left; background: light-dark(rgb(0 0 0 / 0.04), rgb(255 255 255 / 0.06)); }
  .steps button:hover, .sources button:hover { background: light-dark(rgb(0 0 0 / 0.08), rgb(255 255 255 / 0.11)); }
  .steps b, .sources b { display: block; font-weight: 600; overflow-wrap: anywhere; }
  .sources b { color: var(--tone); text-decoration: underline; }
  .suggestion { align-self: flex-start; margin: 6px 18px; padding: 5px 10px; border-radius: 6px; font-size: 12px; font-weight: 600; color: var(--tone); background: light-dark(rgb(0 0 0 / 0.05), rgb(255 255 255 / 0.08)); }
  .suggestion:hover { background: light-dark(rgb(0 0 0 / 0.09), rgb(255 255 255 / 0.13)); }
  footer .opens { opacity: 1; color: var(--tone); }
  footer { display: flex; gap: 12px; }
  footer:empty { display: none; }
  footer button { font-size: 11px; font-weight: 600; opacity: 0.55; }
  footer button:hover { opacity: 1; }
  form { flex: none; display: flex; align-items: center; gap: 8px; margin: 6px; padding: 5px 5px 5px 12px; border-radius: 4px; background: light-dark(rgb(0 0 0 / 0.06), rgb(255 255 255 / 0.06)); }
  form input, form span { flex: 1; min-width: 0; padding: 0; border: 0; outline: 0; background: none; color: inherit; font: 500 14px var(--font); }
  .ask { height: 26px; padding: 0 12px; border-radius: 6px; color: #fff; font-size: 12px; font-weight: 600; background: var(--pale); }
  .ask:disabled { opacity: 0.5; }
  label { flex: none; display: flex; align-items: center; gap: 6px; margin: 0 18px 10px; font-size: 11px; opacity: 0.7; }
  button:focus-visible { outline: 2px solid var(--tone); }
  @media (prefers-reduced-motion: reduce) { .waits i { animation: none; } blockquote i { transition: none; } }
</style>
