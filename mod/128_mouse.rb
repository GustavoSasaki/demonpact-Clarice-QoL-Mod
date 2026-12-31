#==============================================================================
# Mouse support: menus, dialogue, and enemy status icons on hover in battle
#==============================================================================
module Mouse
  CURSOR  = Win32API.new('user32', 'GetCursorPos', 'p', 'i')
  CLIENT  = Win32API.new('user32', 'ScreenToClient', 'lp', 'i')
  RECT    = Win32API.new('user32', 'GetClientRect', 'lp', 'i')
  WINDOW  = Win32API.new('user32', 'GetActiveWindow', '', 'l')
  KEY     = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  BUTTONS = { :left => 1, :right => 2 }
  @down = {}
  @click = {}

  class << self
    attr_reader :x, :y

    def update
      old = [@x, @y]
      @x = @y = nil
      hwnd = WINDOW.call
      read_position(hwnd) if hwnd != 0
      @moved = !@x.nil? && old != [@x, @y]
      BUTTONS.each do |name, code|
        down = KEY.call(code) & 0x8000 != 0
        @click[name] = down && !@down[name] && !@x.nil?
        @down[name] = down
      end
    end

    def read_position(hwnd)
      point = [0, 0].pack('l2')
      rect = [0, 0, 0, 0].pack('l4')
      CURSOR.call(point)
      CLIENT.call(hwnd, point)
      RECT.call(hwnd, rect)
      px, py = point.unpack('l2')
      width, height = rect.unpack('l4')[2, 2]
      return if width <= 0 || height <= 0
      return if px < 0 || py < 0 || px >= width || py >= height
      @x = px * Graphics.width / width
      @y = py * Graphics.height / height
    end

    def moved?
      @moved
    end

    def click?(button)
      @click[button]
    end
  end
end

# Left click acts as confirm, right click as cancel/menu.
class << Input
  unless method_defined?(:mouse_base_update)
    alias mouse_base_update update
    alias mouse_base_trigger? trigger?

    def update
      mouse_base_update
      Mouse.update
    end

    def trigger?(key)
      return true if key == :C && Mouse.click?(:left)
      return true if key == :B && Mouse.click?(:right)
      mouse_base_trigger?(key)
    end
  end
end

class Window_Selectable < Window_Base
  unless method_defined?(:mouse_base_cursor_move)
    alias mouse_base_cursor_move process_cursor_move
    alias mouse_base_handling process_handling
  end

  def mouse_item
    return nil unless Mouse.x && visible && open?
    left = x
    top = y
    if viewport
      left += viewport.rect.x - viewport.ox
      top += viewport.rect.y - viewport.oy
    end
    mx = Mouse.x - left - padding
    my = Mouse.y - top - padding
    return nil if mx < 0 || my < 0
    return nil if mx >= width - padding * 2 || my >= height - padding * 2
    item_max.times do |i|
      r = item_rect(i)
      cx = mx + ox
      cy = my + oy
      return i if cx >= r.x && cx < r.x + r.width && cy >= r.y && cy < r.y + r.height
    end
    nil
  end

  def process_cursor_move
    mouse_base_cursor_move
    return unless cursor_movable? && Mouse.moved? && !@cursor_all
    i = mouse_item
    return if i.nil? || i == index
    select(i)
    Sound.play_cursor
  end

  # A left click only confirms when it lands on an item.
  def process_handling
    if open? && active && Mouse.click?(:left) && !@cursor_all
      i = mouse_item
      return if i.nil?
      select(i) if i != index && cursor_movable?
    end
    mouse_base_handling
  end
end

class Spriteset_Battle
  # Frontmost living enemy with a visible pixel under the pointer.
  def mouse_enemy_sprite
    return nil unless Mouse.x
    hits = @enemy_sprites.select do |s|
      next false unless s.bitmap && s.visible && s.opacity > 0
      next false unless s.battler && s.battler.alive?
      px = Mouse.x - (s.x - s.ox) + s.viewport.ox
      py = Mouse.y - (s.y - s.oy) + s.viewport.oy
      next false if px < 0 || py < 0 || px >= s.bitmap.width || py >= s.bitmap.height
      s.bitmap.get_pixel(px, py).alpha > 0
    end
    hits.max_by {|s| s.z }
  end
end

class Game_Battler
  # [icon, turns] for each visible state and buff. Turns is nil for effects
  # that do not run out by themselves.
  def mouse_status_icons
    items = []
    states.each do |state|
      next if state.icon_index == 0
      turns = mouse_turns(@state_turns[state.id]) if state.auto_removal_timing > 0
      items << [state.icon_index, turns]
    end
    @buffs.each_with_index do |level, param_id|
      next if level == 0
      icon = buff_icon_index(level, param_id)
      items << [icon, mouse_turns(@buff_turns[param_id])]
    end
    items
  end

  # A count of 0 means it wears off after the next action, so show 1.
  def mouse_turns(count)
    [count.to_i, 1].max
  end
end

class Scene_Battle < Scene_Base
  unless method_defined?(:mouse_base_update_basic)
    alias mouse_base_update_basic update_basic
    alias mouse_base_terminate terminate
  end

  def update_basic
    mouse_base_update_basic
    update_mouse_enemy_name
  end

  def update_mouse_enemy_name
    return unless @spriteset
    unless @mouse_name
      @mouse_name = Sprite.new
      @mouse_name.z = 1000
    end
    target = mouse_list_open? ? nil : @spriteset.mouse_enemy_sprite
    items = target ? target.battler.mouse_status_icons : []
    life = target ? mouse_life(target.battler) : nil
    @mouse_name.visible = !items.empty? || !life.nil?
    return unless @mouse_name.visible
    content = [life, items]
    draw_mouse_status(life, items) if content != @mouse_name_text
    width = @mouse_name.bitmap.width
    @mouse_name.x = [[Mouse.x - width / 2, 0].max, Graphics.width - width].min
    @mouse_name.y = [Mouse.y - @mouse_name.bitmap.height - 4, 0].max
  end

  # The box would cover the skill and item lists.
  def mouse_list_open?
    [@skill_window, @item_window].any? {|w| w && w.visible }
  end

  MOUSE_BORDER = 4
  LIFE_WIDTH = 120
  MONSTER_SIGHT = [32, 26]    # Abby, Bob
  PEOPLE_SIGHT = [13, 25]     # Suzan, young George
  GEORGE = 4
  SUZAN_DIED_SKILL = 10       # George only learns Low blow when she dies
  GOLDEN_STICK = 12

  # Forms that look monstrous though the game doesn't mark them as weak to
  # the stick. The same character's ordinary form stays human.
  MONSTER_FORMS = [
    'erick monster1', 'erick monster2', # Erick transformed, incl. Meatslicer
    'richardhentai',                    # Omega Richard
    'Brielle2', 'Brielle2B',            # Omega Commander
    'doggoboi', 'doggoboi2',
    'zack'
  ]

  # Neither human nor monster, so nobody can tell their life: Cheat Bot and
  # Blood Bot.
  NEITHER = ['CheatGOD420']

  # The game's monster-beating skills use the GOLDEN STICK element, so
  # whatever takes far more damage from it is a monster.
  def self.monster_rate?(rate)
    rate >= 9
  end

  # Masochists (battlers 'masoquist ...') take that damage too, but are human.
  def self.monster?(battler_name, rate)
    return false if battler_name.to_s.start_with?('masoquist')
    MONSTER_FORMS.include?(battler_name) || monster_rate?(rate)
  end

  def mouse_life(battler)
    return nil if NEITHER.include?(battler.battler_name)
    monster = Scene_Battle.monster?(battler.battler_name,
                                    battler.element_rate(GOLDEN_STICK))
    seen = $game_party.members.any? do |actor|
      next MONSTER_SIGHT.include?(actor.id) if monster
      PEOPLE_SIGHT.include?(actor.id) || george_after_suzan?(actor)
    end
    seen ? battler.hp.to_s : nil
  end

  def george_after_suzan?(actor)
    actor.id == GEORGE && actor.skill_learn?($data_skills[SUZAN_DIED_SKILL])
  end

  # Up to six icons a row, each followed by its turn count if it has one.
  def draw_mouse_status(life, items)
    @mouse_name_text = [life, items]
    rows = items.each_slice(6).to_a
    widths = rows.map {|row| row.inject(0) {|sum, item| sum + mouse_cell_width(item) } }
    widths << LIFE_WIDTH if life
    width = widths.max + MOUSE_BORDER * 2
    top = MOUSE_BORDER + (life ? 24 : 0)
    height = top + rows.size * 24 + MOUSE_BORDER
    bitmap = @mouse_name.bitmap
    if !bitmap || bitmap.width != width || bitmap.height != height
      bitmap.dispose if bitmap
      bitmap = @mouse_name.bitmap = Bitmap.new(width, height)
    end
    bitmap.clear
    bitmap.fill_rect(0, 0, width, height, Color.new(0, 0, 0, 160))
    if life
      bitmap.draw_text(MOUSE_BORDER, MOUSE_BORDER, width - MOUSE_BORDER * 2, 24, life, 1)
    end
    iconset = Cache.system('Iconset')
    rows.each_with_index do |row, i|
      x = (width - row.inject(0) {|sum, item| sum + mouse_cell_width(item) }) / 2
      y = top + i * 24
      row.each do |item|
        icon, turns = item
        source = Rect.new(icon % 16 * 24, icon / 16 * 24, 24, 24)
        bitmap.blt(x, y, iconset, source)
        bitmap.draw_text(x + 24, y, 20, 24, turns.to_s) if turns
        x += mouse_cell_width(item)
      end
    end
  end

  def mouse_cell_width(item)
    item[1] ? 44 : 24
  end

  def terminate
    if @mouse_name
      @mouse_name.bitmap.dispose if @mouse_name.bitmap
      @mouse_name.dispose
      @mouse_name = nil
      @mouse_name_text = nil
    end
    mouse_base_terminate
  end
end

#==============================================================================
# Stack up to 999 of each item, weapon and armor
#==============================================================================
class Game_Party
  def max_item_number(item)
    999
  end
end

class Window_ShopNumber
  # Digits in the buy/sell quantity box.
  def figures
    3
  end
end
