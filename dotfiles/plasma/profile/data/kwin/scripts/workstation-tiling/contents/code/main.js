// KWin's stock layout has three unused full-height tiles in a 25/50/25 split.
const defaultWidths = [0.25, 0.5, 0.25];
const rightEdge = 4; // Qt::RightEdge

for (const screen of workspace.screens) {
    const tiling = workspace.tilingForScreen(screen);
    const root = tiling && tiling.rootTile;
    if (!root || root.tiles.length !== defaultWidths.length) {
        continue;
    }
    const tiles = Array.from(root.tiles);
    const hasDefaultTiles = tiles.every((tile, index) =>
        !tile.isLayout && tile.windows.length === 0 &&
        Math.abs(tile.relativeGeometry.height - 1) < 0.005 &&
        Math.abs(tile.relativeGeometry.width - defaultWidths[index]) < 0.005);
    if (hasDefaultTiles) {
        tiles[2].remove();
        const left = root.tiles[0];
        left.resizeByPixels((0.65 - left.relativeGeometry.width) * root.absoluteGeometry.width, rightEdge);
    }
}
