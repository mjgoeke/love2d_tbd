local BulletManager = {}

---@class BulletStore
---@field items table[]

---@return BulletStore
function BulletManager.create()
    return { items = {} }
end

---@param store BulletStore
---@param bullet table
function BulletManager.add(store, bullet)
    table.insert(store.items, bullet)
end

---@param store BulletStore
---@param i number
function BulletManager.remove(store, i)
    table.remove(store.items, i)
end

---@param store BulletStore
function BulletManager.clear(store)
    store.items = {}
end

---@param store BulletStore
---@param items table[]
function BulletManager.set(store, items)
    store.items = items
end

---@param store BulletStore
---@return table[]
function BulletManager.list(store)
    return store.items
end

---@param store BulletStore
---@param dt number
---@param opts table
function BulletManager.updateLinear(store, dt, opts)
    for i = #store.items, 1, -1 do
        local bullet = store.items[i]

        if opts.beforeStep then
            opts.beforeStep(bullet, dt)
        end

        opts.step(bullet, dt)

        if opts.isOut(bullet) then
            table.remove(store.items, i)
        end
    end
end

return BulletManager
