// ids.js — edits to a saved list of app ids: the launcher's favorites and the taskbar's
// pins (settings.favorites and settings.pinned). Both bars change the lists here.
//
// A list can hold an app that is not installed right now. It isn't drawn, so no edit of
// what is drawn may drop it or move it. Every function gives back a new list.
.pragma library

function list(ids) { return Array.from(ids || []); }

// Put `id` in the list, at the end, or take it out.
function put(ids, id, on) {
    const all = list(ids);
    if (!on) return all.filter(x => x !== id);
    return all.includes(id) ? all : all.concat([id]);
}
function toggle(ids, id) { return put(ids, id, !list(ids).includes(id)); }

// `order` is the new order of the ids that are drawn. Every other id keeps its place.
function reorder(ids, order) {
    const all = Array.from(new Set(list(ids))), next = order.filter(x => all.includes(x));
    return all.map(x => next.includes(x) ? x : null).reduce((out, x, i) => {
        out.list.push(x === null ? all[i] : next[out.n++]);
        return out;
    }, { list: [], n: 0 }).list;
}

// Move `id` over `by` places among the ids that are drawn, which `drawn(id)` tells.
function move(ids, id, by, drawn) {
    const order = Array.from(new Set(list(ids))).filter(drawn), from = order.indexOf(id);
    if (from < 0) return list(ids);
    order.splice(from, 1);
    order.splice(Math.max(0, Math.min(order.length, from + by)), 0, id);
    return reorder(ids, order);
}
