// Server authority for OpenTCG accounts. Clients may read their own objects, but only
// this module writes them, for a player or for the match server. Nakama runs it in an ES5 engine without Node APIs,
// and needs every RPC handler to be a global function.

var COLLECTION = "opentcg";
// One object per applied update, owned by the system, so a repeated request changes nothing.
var RECEIPTS = "opentcg_receipts";
var SYSTEM = "00000000-0000-0000-0000-000000000000";
var NO_READ: nkruntime.ReadPermissionValues = 0;
var MAX_CHANGES = 16;
var MAX_OBJECTS = 16;
var OWNER_READ: nkruntime.ReadPermissionValues = 1;
var SERVER_WRITE: nkruntime.WritePermissionValues = 0;
var MAX_PAYLOAD = 64 * 1024;
var MAX_DECKS = 50;
var MAX_NAME = 128;
var MAX_CARDS = 500;
var MAX_COPIES = 999;
var MAX_AMOUNT = 1000000000;

function InitModule(ctx: nkruntime.Context, logger: nkruntime.Logger, nk: nkruntime.Nakama, initializer: nkruntime.Initializer) {
    initializer.registerRpc("opentcg_profile_get", rpcProfileGet);
    initializer.registerRpc("opentcg_decks_save", rpcDecksSave);
    initializer.registerRpc("opentcg_decks_load", rpcDecksLoad);
    initializer.registerRpc("opentcg_server_read", rpcServerRead);
    initializer.registerRpc("opentcg_server_update", rpcServerUpdate);
}

// Creates the profile the first time it is asked for.
function rpcProfileGet(ctx: nkruntime.Context, logger: nkruntime.Logger, nk: nkruntime.Nakama, payload: string): string {
    var userId = requireUser(ctx);
    var profile = read(nk, userId, "profile");
    if (profile === null) {
        profile = { created_at: Math.floor(Date.now() / 1000) };
        write(nk, userId, "profile", profile);
    }
    var stats = read(nk, userId, "stats") || {};
    return JSON.stringify({ username: ctx.username, created_at: profile.created_at, wins: stats.wins || 0, losses: stats.losses || 0 });
}

function rpcDecksSave(ctx: nkruntime.Context, logger: nkruntime.Logger, nk: nkruntime.Nakama, payload: string): string {
    var userId = requireUser(ctx);
    write(nk, userId, "decks", parseDecks(payload));
    return JSON.stringify({});
}

function rpcDecksLoad(ctx: nkruntime.Context, logger: nkruntime.Logger, nk: nkruntime.Nakama, payload: string): string {
    return JSON.stringify({ value: read(nk, requireUser(ctx), "decks") });
}

// Takes {user_id, keys}. Returns the wallet and, for each key, {value, version}.
function rpcServerRead(ctx: nkruntime.Context, logger: nkruntime.Logger, nk: nkruntime.Nakama, payload: string): string {
    requireServer(ctx);
    var data = parseRequest(payload);
    if (!isText(data.user_id) || !Array.isArray(data.keys) || data.keys.length > MAX_OBJECTS || !data.keys.every(isText)) {
        throw rejected("Send a user and a list of keys.");
    }
    var objects: { [key: string]: any } = {};
    data.keys.forEach(function (key: string) { objects[key] = { value: {}, version: "" }; });
    if (data.keys.length > 0) {
        nk.storageRead(data.keys.map(function (key: string) { return { collection: COLLECTION, key: key, userId: data.user_id }; })).forEach(function (object) {
            objects[object.key] = { value: object.value, version: object.version || "" };
        });
    }
    return JSON.stringify({ wallet: nk.accountGetId(data.user_id).wallet, objects: objects });
}

// Takes {id, changes: [{user_id, wallet, objects}]} and applies everything or nothing.
function rpcServerUpdate(ctx: nkruntime.Context, logger: nkruntime.Logger, nk: nkruntime.Nakama, payload: string): string {
    requireServer(ctx);
    var data = parseRequest(payload);
    if (!isText(data.id) || !Array.isArray(data.changes) || data.changes.length < 1 || data.changes.length > MAX_CHANGES) {
        throw rejected("Send an update ID and between 1 and " + MAX_CHANGES + " changes.");
    }
    var writes: nkruntime.StorageWriteRequest[] = [
        { collection: RECEIPTS, key: data.id, userId: SYSTEM, value: {}, version: "*", permissionRead: NO_READ, permissionWrite: SERVER_WRITE }
    ];
    var wallets: nkruntime.WalletUpdate[] = [];
    data.changes.forEach(function (change: any) {
        if (!isObject(change) || !isText(change.user_id) || !isObject(change.wallet || {}) || !isObject(change.objects || {})) {
            throw rejected("A change is invalid.");
        }
        var wallet = change.wallet || {};
        Object.keys(wallet).forEach(function (currency) {
            if (!isInteger(wallet[currency], -MAX_AMOUNT, MAX_AMOUNT)) {
                throw rejected("A wallet change must be a whole number.");
            }
        });
        if (Object.keys(wallet).length > 0) {
            wallets.push({ userId: change.user_id, changeset: wallet, metadata: { update: data.id } });
        }
        var objects = change.objects || {};
        if (Object.keys(objects).length > MAX_OBJECTS) {
            throw rejected("A change has too many objects.");
        }
        Object.keys(objects).forEach(function (key) {
            var object = objects[key];
            if (!isText(key) || !isObject(object) || !isObject(object.value) || typeof object.version !== "string") {
                throw rejected("An object needs a value and the version that was read.");
            }
            // "*" writes only when the object does not exist yet.
            writes.push({ collection: COLLECTION, key: key, userId: change.user_id, value: object.value, version: object.version || "*", permissionRead: OWNER_READ, permissionWrite: SERVER_WRITE });
        });
    });
    if (wasApplied(nk, data.id)) {
        return JSON.stringify({ applied: true });
    }
    try {
        nk.multiUpdate([], writes, [], wallets, true);
    } catch (error) {
        // Nothing was written. Find out why, without relying on the text of the error.
        if (wasApplied(nk, data.id)) {
            return JSON.stringify({ applied: true });
        }
        if (isOutdated(nk, writes)) {
            return JSON.stringify({ applied: false, conflict: true });
        }
        logger.warn("Update %s refused: %s", data.id, String((error as any).message || error));
        throw rejected("The update was refused. Check the players and that no balance becomes negative.", nkruntime.Codes.FAILED_PRECONDITION);
    }
    return JSON.stringify({ applied: true });
}

function wasApplied(nk: nkruntime.Nakama, id: string): boolean {
    return nk.storageRead([{ collection: RECEIPTS, key: id, userId: SYSTEM }]).length > 0;
}

function isOutdated(nk: nkruntime.Nakama, writes: nkruntime.StorageWriteRequest[]): boolean {
    return writes.some(function (write) {
        var found = nk.storageRead([{ collection: write.collection, key: write.key, userId: write.userId as string }]);
        return (found.length > 0 ? found[0].version : "*") !== write.version;
    });
}

// Only calls made with the HTTP key, which players never have, carry no user.
function requireServer(ctx: nkruntime.Context): void {
    if (ctx.userId) {
        throw rejected("Only the match server may do this.", nkruntime.Codes.PERMISSION_DENIED);
    }
}

// Calls made with the HTTP key have no user and may not touch player data.
function requireUser(ctx: nkruntime.Context): string {
    if (!ctx.userId) {
        throw rejected("A logged in player is required.", nkruntime.Codes.UNAUTHENTICATED);
    }
    return ctx.userId;
}

function read(nk: nkruntime.Nakama, userId: string, key: string): { [key: string]: any } | null {
    var objects = nk.storageRead([{ collection: COLLECTION, key: key, userId: userId }]);
    return objects.length > 0 ? objects[0].value : null;
}

function write(nk: nkruntime.Nakama, userId: string, key: string, value: { [key: string]: any }): void {
    nk.storageWrite([{ collection: COLLECTION, key: key, userId: userId, value: value, permissionRead: OWNER_READ, permissionWrite: SERVER_WRITE }]);
}

// Checks shape and size only: which cards a player may use is not decided here.
function parseDecks(payload: string): { [key: string]: any } {
    var data = parseRequest(payload);
    if (!Array.isArray(data.decks) || data.decks.length < 1 || data.decks.length > MAX_DECKS) {
        throw rejected("Send between 1 and " + MAX_DECKS + " decks.");
    }
    if (!isInteger(data.active_deck, 0, data.decks.length - 1)) {
        throw rejected("The active deck is invalid.");
    }
    var decks = data.decks.map(function (deck: any) {
        if (!isObject(deck) || typeof deck.name !== "string" || deck.name.length > MAX_NAME || !isObject(deck.cards)) {
            throw rejected("A deck has an invalid name or card list.");
        }
        var names = Object.keys(deck.cards);
        if (names.length > MAX_CARDS) {
            throw rejected("A deck lists too many cards.");
        }
        names.forEach(function (name) {
            if (name.length > MAX_NAME || !isInteger(deck.cards[name], 1, MAX_COPIES)) {
                throw rejected("A deck has an invalid card quantity.");
            }
        });
        // Only known fields are stored.
        return { name: deck.name, cards: deck.cards };
    });
    return { decks: decks, active_deck: data.active_deck };
}

function parseRequest(payload: string): { [key: string]: any } {
    if (!payload || payload.length > MAX_PAYLOAD) {
        throw rejected("The data is empty or too large.");
    }
    var data: any;
    try {
        data = JSON.parse(payload);
    } catch (error) {
        throw rejected("The data is not valid JSON.");
    }
    if (!isObject(data)) {
        throw rejected("The data is not valid JSON.");
    }
    return data;
}

function isText(value: any): boolean {
    return typeof value === "string" && value.length > 0 && value.length <= MAX_NAME;
}

function isObject(value: any): boolean {
    return typeof value === "object" && value !== null && !Array.isArray(value);
}

function isInteger(value: any, low: number, high: number): boolean {
    return typeof value === "number" && Math.floor(value) === value && value >= low && value <= high;
}

function rejected(message: string, code: nkruntime.Codes = nkruntime.Codes.INVALID_ARGUMENT): nkruntime.Error {
    return { message: message, code: code };
}
