-- Keep the expanded cards inside the consumable row, even next to expanded Jokers.
local function can_zoom(area)
    return area and area == G.consumeables and area ~= G.jokers
        and not Cartomancer.SETTINGS.hide_consumables and #area.cards >= 4
end

local function remove_controls(area)
    local box = area.children.cart_consumable_controls
    if box then
        area.children.cart_consumable_controls = nil
        box:remove()
    end
end

local function refresh(area)
    area:align_cards()
    area:hard_set_cards()
end

local function set_position(area, percent)
    area.cart_consumable_zoom = math.min(100, math.max(0, percent))

    -- Keep the slider fill in sync with mouse wheel and card selection.
    local box = area.children.cart_consumable_controls
    local fill = box and box:get_UIE_by_ID('cart_consumable_slider')
    if fill then
        fill.T.w = fill.config.ref_table.w * area.cart_consumable_zoom / 100
        fill.config.w = fill.T.w
    end
end

local function focused_index(area)
    return 1 + math.floor(0.5 + area.cart_consumable_zoom * (#area.cards - 1) / 100)
end

G.FUNCS.cartomancer_zoom_consumables = function()
    local area = G.consumeables
    if not can_zoom(area) then return end

    area.cart_consumables_expanded = not area.cart_consumables_expanded
    area.cart_consumable_zoom = area.cart_consumable_zoom or 0
    area.cart_last_consumable = nil
    remove_controls(area)
    refresh(area)
end

-- Let the game handle sorting, dragging, rotation and highlight height first.
local align_cards = CardArea.align_cards
function CardArea:align_cards(...)
    local result = align_cards(self, ...)
    if not self.cart_consumables_expanded or not can_zoom(self) then return result end

    local count = #self.cards
    local selected = self.highlighted and self.highlighted[1]
    if selected ~= self.cart_last_consumable then
        self.cart_last_consumable = selected
        if selected then
            for i, card in ipairs(self.cards) do
                if card == selected then
                    set_position(self, 100 * (i - 1) / (count - 1))
                    break
                end
            end
        end
    end

    local focus = focused_index(self)
    local center = focus == 1 and 0 or focus == count and 1 or 0.5
    local span = math.max(0, self.T.w - self.card_w)
    for i, card in ipairs(self.cards) do
        if not card.states.drag.is and not card.disable_align then
            -- Spread the focused card and its neighbours. Reserve 4% of the
            -- width for the stacks at the edges so their centers stay ordered.
            local x = math.min(1, math.max(0, center + (i - focus) * 0.46))
            x = 0.96 * x + 0.04 * (i - 1) / (count - 1)
            card.T.x = self.T.x + span * x + (self.card_w - card.T.w) / 2
        end
    end
    return result
end

function Cartomancer.draw_consumable_controls(area)
    if not can_zoom(area) then
        area.cart_consumables_expanded = false
        area.cart_last_consumable = nil
        remove_controls(area)
        return
    end
    if not area.states.visible then return end

    if not area.children.cart_consumable_controls then
        local slider
        if area.cart_consumables_expanded then
            slider = create_slider({
                id = 'cart_consumable_slider', w = math.max(1, area.T.w - 1.42), h = 0.4,
                ref_table = area, ref_value = 'cart_consumable_zoom', min = 0, max = 100,
                decimal_places = 2, hide_val = true, colour = G.C.CHIPS,
            })
            slider.config.padding = 0
        end

        area.children.cart_consumable_controls = UIBox {
            definition = {
                n = G.UIT.ROOT, config = {align = 'cm', padding = 0.07, colour = G.C.CLEAR}, nodes = {
                    {n = G.UIT.R, config = {align = 'tm', padding = 0.07, no_fill = true}, nodes = {
                        {n = G.UIT.C, config = {align = 'cm'}, nodes = {
                            UIBox_button({
                                id = 'zoom_consumables', button = 'cartomancer_zoom_consumables',
                                label = {localize('carto_jokers_zoom')}, minh = 0.45, minw = 1,
                                col = false, scale = 0.3, colour = G.C.CHIPS,
                            })
                        }},
                        slider,
                    }}
                }
            },
            config = {align = 't', bond = 'Strong', parent = area},
        }
    end
    area.children.cart_consumable_controls:draw()
end

local wheelmoved = love.wheelmoved
function love.wheelmoved(x, y, ...)
    local area = G and G.consumeables
    local controller = G and G.CONTROLLER
    local target = controller and controller.hovering and controller.hovering.target
    if y ~= 0 and area and area.cart_consumables_expanded and can_zoom(area)
        and area.states.visible and not G.OVERLAY_MENU and not G.SETTINGS.paused
        and target and (target == area or target.area == area) and not controller.locked
        and not (controller.dragging and controller.dragging.target) then
        local index = focused_index(area) + (y > 0 and -1 or 1)
        set_position(area, 100 * (index - 1) / (#area.cards - 1))
        refresh(area)
        return
    end
    if wheelmoved then return wheelmoved(x, y, ...) end
end
