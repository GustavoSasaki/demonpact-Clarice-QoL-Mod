# Runs real event data through the game's real interpreter, with the rest faked.
require_relative 'test_helper'
require 'tmpdir'
require 'zlib'

# The unpacked game (tools/unpack.py). Its files are never part of this repo.
GAME = ENV.fetch('DEMONPACT_GAME')

module RPG
  class AudioFile; def play(*); end; end
  class BGM < AudioFile; end
  class BGS < AudioFile; end
  class SE < AudioFile; end
  class ME < AudioFile; end
  class MoveRoute; end
  class MoveCommand; end
  class CommonEvent; attr_reader :list; end
  class EventCommand
    attr_reader :code, :indent, :parameters
    def initialize(code = 0, indent = 0, parameters = [])
      @code, @indent, @parameters = code, indent, parameters
    end
  end
  class Map
    attr_reader :events
    class Encounter; end
  end
  class Event
    attr_reader :pages
    class Page
      attr_reader :list
      class Condition; end
      class Graphic; end
    end
  end
  class Tileset; end
  class Troop
    attr_reader :pages
    class Member; end
    class Page
      attr_reader :list
      class Condition; end
    end
  end
end
class Table; def self._load(_s); new; end; end
class Tone; def self._load(_s); new; end; end
def Color._load(_s); new; end

module GameData
  DIR = "#{GAME}/Data"

  def self.load(name)
    Marshal.load(File.binread("#{DIR}/#{name}.rvdata2"))
  end

  def self.map_event(map, id, page = 0)
    load(format('Map%03d', map)).events[id].pages[page].list
  end

  def self.common_events
    events = load('CommonEvents')
    # The choice animations are only pictures and sounds.
    [64, 135].each { |id| events[id].instance_variable_set(:@list, [RPG::EventCommand.new]) }
    events
  end
end

FakeActor = Struct.new(:id, :name, :skills, :mhp) do
  attr_reader :class_id, :equips, :graphic
  def level; @level || 1; end
  def change_level(level, _show); @level = level; end
  def change_class(class_id); @class_id = class_id; end
  def change_equip_by_id(slot, item); (@equips ||= {})[slot] = item; end
  def set_graphic(*graphic); @graphic = graphic; end
  def learn_skill(id); skills << id; end
  def forget_skill(id); skills.delete(id); end
  def skill_learn?(skill); skills.include?(skill); end
  def add_param(_id, value); self.mhp += value; end
  def setup(_id); end
end

class Game_Player
  def refresh; end
end

class FakeParty
  attr_reader :ids, :items, :gold

  def initialize
    @ids, @items, @gold = [1], Hash.new(0), 0
  end

  def in_battle; false; end
  def add_actor(id); @ids << id unless @ids.include?(id); end
  def remove_actor(id); @ids.delete(id); end
  def members; @ids.map { |id| $game_actors[id] }; end
  def all_members; members; end
  def gain_item(item, n, *); @items[item] += n; end
  def gain_gold(n); @gold += n; end
end

# Shows every message at once and picks the queued answer for each choice.
class Game_Message
  attr_accessor :face_name, :face_index, :background, :position,
                :choice_cancel_type, :choice_proc, :visible, :scroll_mode
  attr_reader :texts, :choices, :menus, :answers

  def initialize
    @texts, @choices, @menus, @answers = [], [], [], []
  end

  def add(text); @texts << text; end
  def all_text; @texts.join("\n"); end

  def busy?
    if @choice_proc
      @menus << @choices.dup
      answer = @answers.shift or raise "no answer for #{@choices}"
      @choice_proc.call(answer.is_a?(String) ? @choices.index(answer) : answer)
      @choice_proc = nil
      @choices.clear
    end
    false
  end

  def choice?; false; end
end

class Window_Base
  # Like the engine, which turns backslashes into escape characters.
  def convert_escape_characters(text); text.to_s.tr('\\', "\e"); end
end

# The two parts of the message window that wait on the player.
class Window_Message < Window_Base
  attr_accessor :pause
  attr_reader :show_fast

  def process_all_text; end

  def input_pause; raise 'the mod should replace this'; end
  def update_show_fast; @show_fast = true if Input.trigger?(:C); end
end

class Window_NameEdit
  attr_reader :name

  def initialize(actor, max_char)
    @actor, @max_char, @name = actor, max_char, actor.name
  end

  def add(ch)
    @name += ch if @name.size < @max_char
  end

  def back; @name = @name[0...-1]; end
end

# Counts how often the grid gets to look at the game's buttons.
class Window_NameInput
  attr_reader :handled, :confirmed

  def initialize(edit_window)
    @edit_window, @handled, @confirmed = edit_window, 0, 0
  end

  def update
    process_cursor_move
    process_handling
  end

  def active; true; end
  def open?; true; end
  def process_cursor_move; end
  def process_handling; @handled += 1; end
  def on_name_ok; @confirmed += 1; end
end

# The title menu builds its own list, as Window_Command does.
class Window_TitleCommand
  attr_accessor :x, :y, :width

  # The engine's height: one 24px row a command, and 12px padding.
  def height; @list.size * 24 + 24; end

  def initialize
    @list = []
    make_command_list
  end

  def make_command_list
    [:new_game, :continue, :shutdown].each { |s| add_command(s.to_s, s) }
  end

  def add_command(name, symbol); @list << { :name => name, :symbol => symbol }; end
  def symbols; @list.map { |c| c[:symbol] }; end
end

class Scene_Title
  def create_command_window; end
end

# The stock number of save files, which the mod raises.
module DataManager
  def self.savefile_max; 16; end
end

class Scene_Map < Scene_Base
  def update; end
end

class Window_ChoiceList
  attr_reader :index

  def initialize(index); @index = index; end
  def call_ok_handler; end
  def call_cancel_handler; end
end

# The fake battle scene's own update_basic doesn't call up to Scene_Base.
module BattleBasics
  def update_basic; Scene_Base.instance_method(:update_basic).bind(self).call; end
end

# Each frame the open log draws takes the next set of held keys.
def Graphics.script=(frames); @script = frames; end
def Graphics.script; @script ||= []; end
def Graphics.update
  raise 'the log never closed' if Graphics.script.empty?
  Fake.keys = Graphics.script.shift
  Fake.triggers = [] if Graphics.script.empty?
end

class Game_System
  attr_accessor :save_disabled
end

class FakeScreen
  def method_missing(*); self; end
end

module SceneManager
  class << self
    attr_accessor :typed, :picks, :opened, :scene, :prefills

    def call(scene)
      @opened << scene
      self.scene = FakeScene.new(scene)
      SecretCodes.pending = picks.shift if scene.name == 'Scene_SecretCodes'
    end

    def goto(scene); @opened << scene; end
    def scene_is?(_c); false; end
  end

  FakeScene = Struct.new(:kind) do
    def prepare(actor_id, max)
      SceneManager.prefills << $game_actors[actor_id].name
      $game_actors[actor_id].name = SceneManager.typed.shift[0, max]
    end
  end
end

class Scene_Name; end
class Scene_Title; end

class Game_Player
  attr_reader :transfers

  def initialize; @transfers = []; end
  def reserve_transfer(*args); @transfers << args; end
  def transfer?; false; end

  # Walking: a step finishes at once, so every frame can take another.
  attr_accessor :vehicle
  attr_reader :x, :y, :direction, :actions, :visited

  def place(x, y)
    @x, @y, @direction, @actions, @visited = x, y, 2, 0, []
  end

  def movable?; true; end
  def set_direction(d); @direction = d; end
  def move_by_input; move_straight(Input.dir4) if Input.dir4 > 0; end

  def passable?(x, y, d)
    $game_map.open?($game_map.round_x_with_direction(x, d),
                    $game_map.round_y_with_direction(y, d))
  end

  def move_straight(d)
    @direction = d
    @move_succeed = passable?(@x, @y, d)
    return unless @move_succeed
    @x = $game_map.round_x_with_direction(@x, d)
    @y = $game_map.round_y_with_direction(@y, d)
    @visited << [@x, @y]
  end

  def check_action_event
    @actions += 1
    true
  end

  def get_on_off_vehicle; false; end
  def dash?; !@vehicle && !$game_map.disable_dash? && Input.press?(:A); end
end

class Scene_MenuBase
  attr_reader :left

  def start; end
  def return_scene; @left = true; end
end

class Window_Help
  attr_reader :text, :height

  def initialize(_lines = 2); @height = 72; end
  def set_text(text); @text = text; end
end

# The parts of the real selectable window that the code list draws with.
class CursorRect
  attr_reader :rect
  def set(rect); @rect = rect.dup; end
end

class Window_Selectable
  attr_reader :drawn
  attr_accessor :z
  attr_writer :help_window

  def set_handler(*); end
  def activate; end
  def line_height; 24; end
  def normal_color; end
  def change_color(*); end
  def item_rect_for_text(i); Rect.new(4, i * 24, 512, 24); end

  def refresh
    @drawn = []
    item_max.times { |i| draw_item(i) }
  end

  def draw_text_ex(_x, _y, text); @drawn << text; end

  # Cursor and scrolling, as in the engine, on a screen of five rows.
  attr_reader :index
  def select(i); @index = i; update_cursor; end
  def update_cursor; end
  def item_rect(i); Rect.new(0, i * 24, 512, 24); end
  def cursor_rect; @cursor_rect ||= CursorRect.new; end
  def top_row; @top_row || 0; end
  def top_row=(row); @top_row = [row, 0].max; end
  def page_row_max; 5; end
  def bottom_row; top_row + page_row_max - 1; end
  def bottom_row=(row); self.top_row = row - (page_row_max - 1); end
  # The rows the highlight covers.
  def highlighted
    (cursor_rect.rect.y / 24...(cursor_rect.rect.y + cursor_rect.rect.height) / 24).to_a
  end
  def update; end
  attr_reader :sized_for_all_lines
  def create_contents; @sized_for_all_lines = true; end
  def dispose; @disposed = true; end
  attr_reader :disposed

  def draw_text(*args)
    @drawn << args[args[0].is_a?(Rect) ? 1 : 4]
  end
end

load "#{GAME}/Scripts/040 Game_Interpreter.rb"

class Game_Interpreter
  # Pictures, sounds, fades and pauses don't matter here.
  [205, 221, 222, 224, 230, 231, 232, 235, 241, 242, 250].each do |code|
    define_method("command_#{code}") {}
  end
end

# The parts of the engine that translations pass through.
module RPG
  class BaseItem
    attr_accessor :name, :description
    def initialize(name = '', description = ''); @name, @description = name, description; end
  end
  class Actor < BaseItem; attr_accessor :nickname; end
  class Skill < BaseItem; attr_accessor :message1, :message2; end
  class State < BaseItem; attr_accessor :message1, :message2, :message3, :message4; end
end

class Window_ScrollText < Window_Base; end
class Game_Actor < Game_Battler; attr_accessor :nickname; end

module Vocab
  ShopBuy = 'Buy'
end

# The mod's scripts, in the game's order. The tests run in English.
load File.expand_path('../mod/121_languages.rb', __dir__)
Lang.use(nil)

# The other mod scripts, in the order the game loads them.
%w[129_codes_and_extras 130_walk].each do |name|
  file = File.expand_path("../mod/#{name}.rb", __dir__)
  load file if File.exist?(file)
end

class EventTestCase < Minitest::Test
  HINT_DATA = "#{GAME}/Data"

  def setup
    @dir = Dir.mktmpdir
    SecretStore.path = File.join(@dir, 'codes')
    Lang.dir = File.join(@dir, 'no languages')
    SeenMessages.path = File.join(@dir, 'seen')
    SeenMessages.reload
    SecretStore.reload
    new_game
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  # Everything a save file holds starts over; the secret store does not.
  def new_game
    $game_switches = Hash.new(false)
    $game_variables = Hash.new(0)
    $game_actors = Hash.new { |h, id| h[id] = FakeActor.new(id, '', [], 100) }
    $game_party = FakeParty.new
    $game_message = Game_Message.new
    $game_system = Game_System.new
    $game_player = Game_Player.new
    $game_map = Struct.new(:map_id, :screen, :need_refresh).new(1, FakeScreen.new, false)
    $game_temp = Struct.new(:fade_type).new
    $data_items = Hash.new { |_h, id| "item#{id}" }
    $data_weapons = Hash.new { |_h, id| "weapon#{id}" }
    $data_armors = Hash.new { |_h, id| "armor#{id}" }
    $data_actors = Hash.new(true)
    $data_classes = Hash.new(true)
    $data_skills = Hash.new { |_h, id| id }
    $data_common_events = GameData.common_events
    SceneManager.typed, SceneManager.picks, SceneManager.opened = [], [], []
    SceneManager.prefills = []
  end

  def run_event(list, *answers)
    $game_message.answers.concat(answers)
    interpreter = Game_Interpreter.new
    interpreter.setup(list)
    500.times do
      interpreter.update
      return unless interpreter.running?
    end
    flunk 'event never finished'
  end

  def said?(words)
    $game_message.texts.any? { |t| t.include?(words) }
  end
end
