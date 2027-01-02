// Yor's mark (desktop/brand/yor-mark.svg) on its 64 px canvas: the foot, the left arm and the right one, each a shape to fill.
export const pieces = ["M32 21C37 23.2 40 27.1 40 32.5V53A8 8 0 0 1 24 53V32.5C24 27.1 27 23.2 32 21Z",
  "M32 37C17 37 6.4 26.3 5.04 11.8A8 8 0 0 1 20.96 10.2C21.7 16.8 25.7 21 32 21Z",
  "M32 37C47 37 57.6 26.3 58.96 11.8A8 8 0 0 0 43.04 10.2C42.3 16.8 38.3 21 32 21Z"];
/** The order they are drawn in, the foot over the arms. */
export const order = [1, 2, 0];
/** The white outline round the three, drawn under them; its thin violet line (`edge`) keeps it visible on white. */
export const outline = "M22 37.5C11.3 33.9 3.9 24.7 3.05 12A10 10 0 0 1 22.95 10C23.5 15.3 26.8 19 32 19S40.5 15.3 41.05 10A10 10 0 0 1 60.95 12C60.1 24.7 52.7 33.9 42 37.5V53A10 10 0 0 1 22 53Z", edge = "#7269a1";
