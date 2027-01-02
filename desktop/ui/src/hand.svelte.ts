// What a click on a row does (CraCore's SidebarRowPress, ToggleRowClick, SpaceHeaderLook and FavoriteClick), Ctrl for ⌘.
import type { Command, Row, Space } from "./host";

type Send = (c: Command) => void;
/** The keys held, for the buttons of the row under the pointer [SpaceListView.modifierMonitor]. `alt`: Alt alone. */
export const held = $state({ ctrl: false, alt: false });
export function keysHeld(e: { ctrlKey: boolean; altKey: boolean; shiftKey: boolean; metaKey: boolean }): void {
  held.ctrl = e.ctrlKey;
  held.alt = altOnly(e);
}
export const altOnly = (e: { ctrlKey: boolean; altKey: boolean; shiftKey: boolean; metaKey: boolean }): boolean => e.altKey && !e.ctrlKey && !e.shiftKey && !e.metaKey;
/** Alt adds a tab to the open page's split: a page is open, with room beside it [TabRowView.canJoin]. */
export const canJoin = (open: boolean): boolean => !open && hand.canSplit && (hand.panes.length || 1) < hand.most;
/** Alt puts the open tab on the left of this split, in Today and not open [SplitRowView.joinPair]. */
export const joinsSplit = (row: Row, open: boolean, pinned: boolean): boolean => !!row.split?.joins && !open && !pinned && hand.canSplit && !hand.panes.length;
/** What every row needs to know of the window: the rows picked, whether a tab with a page is open to split with, folders as cards. */
export const hand = $state<{ picks: string[]; canSplit: boolean; cards: boolean; /** Cards in Today only: Pinned keeps Arc's folders. */ today?: boolean; /** Normalize space icon sizes. */ even?: boolean; /** Panes a split holds. */ most: number; /** Settings: a tab let go on another only moves. */ moves?: boolean; /** The split on screen's. */ panes: string[]; /** Close Tab's, for its button's help. */ closeKeys?: string }>({ picks: [], canSplit: false, cards: false, most: 4, panes: [] });

/** [AppSettings.cards(inToday:)] Whether folders are on cards in Pinned, or in Today. */
export const carded = (pinned: boolean): boolean => hand.cards && !(hand.today && pinned);
/** The dragged rows leave the list for a gap. With Cards in Today only the line shows instead, in both parts. */
export const gapsOpen = (): boolean => hand.cards && !hand.today;

let pressed: string | undefined;
/** [SidebarRowPress.selectsOnPress] A plain press opens the tab, before it is let go or dragged; a drag of picks, or one meant for
    the split on screen, leaves the page where it is. */
export function pressTab(e: MouseEvent, row: Row, send: Send): void {
  pressed = undefined;
  if (e.button || e.detail !== 1 || e.ctrlKey || e.shiftKey || e.altKey || e.metaKey || row.opensInToday || hand.picks.length > 1 && hand.picks.includes(row.id) || hand.panes.length && !hand.panes.includes(row.id)) return;
  pressed = row.id;
  send({ do: "selectTab", id: row.id, title: "press" });
}

export function clickTab(e: MouseEvent, row: Row, open: boolean, send: Send): void {
  const done = pressed === row.id && e.detail === 1;
  pressed = undefined;
  if (done) return;
  if (e.ctrlKey || e.shiftKey) return send({ do: "picks", id: row.id, title: "pick", on: e.shiftKey });
  if (row.opensInToday && !e.altKey) return send({ do: "selectTab", id: row.id, title: "row" });
  if (e.detail === 2) return send({ do: "act", id: row.id, title: "rename" });
  if (e.altKey && !open && hand.canSplit) return send({ do: "act", id: row.id, title: "openInSplit" });
  send({ do: "selectTab", id: row.id });
}

/** `lent`: it lives in another window, and opens as a tab of this one. `open`: its page is the one in the window. */
export function clickFavorite(e: MouseEvent, row: Row, send: Send, lent = false, open = false): void {
  if (!lent && e.ctrlKey && !e.shiftKey && !e.altKey) return send({ do: "act", id: row.id, title: "separateFavorite" });
  // The pane whose cell it is, or with an icon of its own the one that had focus last [FavoriteTileCells.pressedPane].
  const pane = row.split && (row.split.emoji || row.split.symbol ? row.split.last ?? row.children[0]?.id : (e.target as Element | null)?.closest<HTMLElement>("[data-pane]")?.dataset.pane);
  if (!lent && e.altKey && !e.ctrlKey && !e.shiftKey && !e.metaKey && !open && hand.canSplit) {
    // The second of two quick ones leaves the split the first one made.
    if (e.detail < 2) send({ do: "act", id: pane || row.id, title: "openInSplit" });
    return;
  }
  if (!lent && e.detail === 2 && row.away) return send({ do: "act", id: row.id, title: "backToPinned" });
  send({ do: "selectTab", id: pane || row.id });
}

let rests: ReturnType<typeof setTimeout> | undefined, over = false;
/** The pointer goes over the tab list, or drags over it: nothing moves under it by itself until it has rested there [TidyTabs.Automatic.pointerRest]. */
export function usesList(send: Send): void {
  if (rests === undefined) send({ do: "listInUse", on: true });
  over = true;
  clearTimeout(rests);
  rests = setTimeout(() => {
    rests = undefined;
    // `n`: it is still there, and the keys held count.
    send({ do: "listInUse", on: false, n: 1 });
  }, 5000);
}
export function leavesList(send: Send): void {
  if (!over) return;
  clearTimeout(rests);
  rests = undefined;
  over = false;
  send({ do: "listInUse", on: false });
}

/** [ToggleRowClick.renameWindow] */
export const renameWindow = 250;
let last: { id: string; at: number } | undefined;
/** The second click on a name, soon after one that toggled: that one is undone, and the name is a field. */
function again(id: string, now = performance.now()): boolean {
  const twice = last?.id === id && now - last.at <= renameWindow;
  last = twice ? undefined : { id, at: now };
  return twice;
}

export function clickFolder(e: MouseEvent, row: Row, send: Send): void {
  // Arc's Tidy Tabs header is only a name.
  if (row.kind === "tabs" && !hand.cards) return;
  if (e.ctrlKey || e.shiftKey) return send({ do: "picks", id: row.id, title: "pick", on: e.shiftKey });
  const name = !!(e.target as Element).closest?.(".title"), rename = again(name ? row.id : "") && name;
  send({ do: "toggleFolder", id: row.id });
  if (rename && row.kind !== "tabs") send({ do: "act", id: row.id, title: "rename" });
}

export function clickHeader(space: Space, send: Send): void {
  if (!space.pinned.length) return send({ do: "act", id: space.id, title: "rename" });
  const rename = again(space.id);
  send({ do: "act", id: space.id, title: "togglePinned" });
  if (rename) send({ do: "act", id: space.id, title: "rename" });
}
