# Fake RGSS3 engine: just enough for the mod script to load outside the game.
require 'minitest/autorun'

# What the fake Windows and engine report; reset before every test.
module Fake
  class << self
    attr_accessor :cursor, :client, :window, :keys, :triggers, :held, :sounds, :caps

    def reset
      self.cursor = [0, 0]
      self.client = [544, 416]
      self.window = 1
      self.keys = {}
      self.triggers = []
      self.held = []
      self.caps = false
      self.sounds = 0
    end
  end
  reset
end

class Win32API
  def initialize(_dll, name, _args, _result)
    @name = name
  end

  # Like the real calls, struct results are written into the caller's string.
  def call(*args)
    case @name
    when 'GetCursorPos' then args[0].replace(Fake.cursor.pack('l2'))
    when 'ScreenToClient' then 1
    when 'GetClientRect' then args[1].replace([0, 0, *Fake.client].pack('l4'))
    when 'GetActiveWindow' then Fake.window
    when 'GetKeyState' then Fake.caps ? 1 : 0
    when 'GetAsyncKeyState' then Fake.keys[args[0]] ? 0x8000 : 0
    end
  end
end

module Graphics
  def self.width; 544; end
  def self.height; 416; end
end

module Input
  def self.update; end
  def self.trigger?(key); Fake.triggers.include?(key); end
  def self.press?(key); Fake.held.include?(key); end
  def self.dir4; 0; end
end

module Sound
  def self.play_cursor; Fake.sounds += 1; end
end

Rect = Struct.new(:x, :y, :width, :height)
Viewport = Struct.new(:rect, :ox, :oy)
Color = Struct.new(:red, :green, :blue, :alpha)
State = Struct.new(:id, :name, :icon_index, :auto_removal_timing)

# Stands in for the icon sheet, so blits can be told apart from other bitmaps.
module Cache
  def self.system(name); name; end
end

class Game_Battler
  attr_accessor :name, :alive, :hp, :mhp, :golden_stick, :battler_name, :states, :state_turns, :buffs, :buff_turns

  def initialize(name, alive = true)
    @name, @alive = name, alive
    @hp, @mhp = 80, 120
    @golden_stick = 0.3 # a person's rate; monsters take 9.99
    @states, @state_turns, @buffs, @buff_turns = [], {}, [0] * 8, {}
  end

  def alive?; @alive; end

  # Only element 12, GOLDEN STICK, is asked about.
  def element_rate(id); id == 12 ? golden_stick : 1.0; end

  # Same numbering as Game_BattlerBase.
  def buff_icon_index(level, param_id)
    level > 0 ? 64 + (level - 1) * 8 + param_id : 80 + (-level - 1) * 8 + param_id
  end
end

class Bitmap
  attr_reader :width, :height, :texts, :icons, :spots

  def initialize(width, height, alpha = 255)
    @width, @height, @alpha = width, height, alpha
    @texts, @icons, @spots = [], [], []
  end

  def get_pixel(_x, _y); Color.new(0, 0, 0, @alpha); end
  def draw_text(*args); @texts << args[4]; end
  def fill_rect(*_args); end
  def clear; @texts.clear; @icons.clear; @spots.clear; end

  # Records each blitted icon by its index on a 16-wide sheet of 24px icons.
  def blt(x, y, sheet, rect)
    @spots << [x, y] if sheet == 'Iconset'
    @icons << rect.y / 24 * 16 + rect.x / 24 if sheet == 'Iconset'
  end
  def dispose; @disposed = true; end
  def disposed?; @disposed; end
end

class Sprite
  attr_accessor :bitmap, :x, :y, :z, :visible

  def dispose; @disposed = true; end
  def disposed?; @disposed; end
end

class Window_Base; end

# A one-column list with 24px rows, 12px padding, at the top-left corner.
class Window_Selectable < Window_Base
  attr_accessor :x, :y, :width, :height, :padding, :ox, :oy, :viewport,
                :visible, :open, :active, :index, :item_max, :handled

  def initialize(*args)
    item_max = args.size == 1 ? args[0] : 3
    @x = @y = @ox = @oy = @index = @handled = 0
    @width, @height, @padding = 200, 120, 12
    @visible = @open = @active = true
    @item_max = item_max
  end

  def open?; @open; end
  def cursor_movable?; active && open? && item_max > 0; end
  def item_rect(i); Rect.new(0, i * 24, width - padding * 2, 24); end
  def select(i); @index = i; end
  def process_cursor_move; end
  def process_handling; @handled += 1; end
end

class Spriteset_Battle
  attr_accessor :enemy_sprites
end

class Scene_Base
  def update_basic; end
end

class Scene_Battle < Scene_Base
  attr_accessor :spriteset, :skill_window, :item_window
  attr_reader :mouse_name, :terminated

  def update_basic; end
  def terminate; @terminated = true; end
end

# Stock limits from the original scripts, which the mod raises.
class Game_Party
  def max_item_number(_item); 99; end
end

class Window_ShopNumber
  def figures; 2; end
end

load File.expand_path('../mod/128_mouse.rb', __dir__)

class MouseTestCase < Minitest::Test
  LEFT = 1
  RIGHT = 2

  # Start every test with the pointer off screen and both buttons up.
  def setup
    Fake.reset
    party
    Fake.window = 0
    Input.update
    Fake.window = 1
  end

  Member = Struct.new(:id, :skills) do
    def skill_learn?(skill); skills.include?(skill); end
  end

  # Put actors with these ids in the party.
  def party(*ids)
    members = ids.map { |id| Member.new(id, []) }
    $data_skills = Hash.new { |_h, id| id }
    $game_party = Struct.new(:members).new(members)
  end

  # Advance one frame with the pointer at the given client position.
  def frame(x, y, *held)
    Fake.cursor = [x, y]
    Fake.keys = held.map { |code| [code, true] }.to_h
    Input.update
  end
end
