#==============================================================================
# Secret code remake
#==============================================================================

# What is remembered across every save slot and new game.
module SecretStore
  class << self
    attr_writer :path

    def path
      @path || 'SecretCodes.rvdata2'
    end

    def reload
      @data = nil
    end

    def [](key)
      data[key]
    end

    def []=(key, value)
      data[key] = value
      save
    end

    def save
      File.open(path, 'wb') {|f| Marshal.dump(data, f) }
    end

    def data
      @data ||= read
    end

    def read
      return {} unless File.exist?(path)
      File.open(path, 'rb') {|f| Marshal.load(f) }
    rescue ArgumentError, TypeError, EOFError
      {}
    end
  end
end

class Game_Interpreter
  unless method_defined?(:secret_base_101)
    alias secret_base_101 command_101
  end

  def command_101
    text = secret_text_at(@index)
    return if secret_skip_warning(text)
    return secret_base_101 unless text.include?('Do you know any')
    SecretStore[:warned] = true
    return secret_base_101 unless @list.equal?($data_common_events[21].list)
    secret_menu
  end

  # The text of the message starting at the given command.
  def secret_text_at(index)
    lines = []
    lines << @list[index].parameters[0] while @list[index += 1] && @list[index].code == 401
    lines.join(' ')
  end

  # Jumps over the mature theme warning once it has been accepted.
  def secret_skip_warning(text)
    return false unless SecretStore[:warned] && text.include?('This is a mature themed game')
    last = (@index...@list.size).find do |i|
      @list[i].code == 101 && secret_text_at(i).include?('have a nice playthrough')
    end
    return false unless last
    last += 1 while @list[last + 1] && @list[last + 1].code == 401
    @index = last
    true
  end
end

# The codes that can appear in the list. credit, douGGG and the joke codes are
# left out on purpose: they only work when typed.
module SecretCodes
  LIST = [
    ['BLOOD',  'Original, harder story'],
    ['UPgrad', "Upgrades G0R5's skills"],
    ['eeZZZ',  'Easy mode: +50 HP for all'],
    ['gH0STT', 'Walk through walls'],
    ['fl0ppy', 'Save-chan joins'],
    ['suFFer', 'Scroll of darkness'],
    ['cATCH',  '10 sticks'],
    ['PENgin', '1 bullet'],
    ['sOCKs',  '10 used socks'],
    ['Willow', 'Willow joins'],
    ['gothBF', 'Terry joins'],
    ['Alexie', 'Ingrid joins'],
    ['HVmtl',  'Young George joins'],
    ['4NG3L',  'Scroll of light'],
    ['n3oS0L', 'Neo Soul Spear'],
    ['ABAIOG', 'Goiaba joins'],
    ['imRich', "5000 bucks, cheater's licence"],
    ['fknLSE', '3 defeat points'],
    ['hHihHa', 'The STOOPID DEBUG ITEM'],
    ['Bictry', '1 victory point'],
    ['CRO55',  'The Cross'],
    ['GOLDDD', 'Golden stick'],
    ['h0kaGe', 'Abomination counter +20'],
    ['ENGAGE', 'Clarice joins'],
    ['naCAMA', 'Most characters joins']
  ]
  CODES = LIST.map {|row| row[0] }

  class << self
    def discovered
      CODES & (SecretStore[:discovered] || [])
    end

    def discover(code)
      return unless CODES.include?(code)
      known = SecretStore[:discovered] || []
      SecretStore[:discovered] = known + [code] unless known.include?(code)
    end

    # Messages give a code away by putting it in quotes.
    def discover_in(text)
      text.scan(/"(\w+)"/) {|match| discover(match[0]) }
    end
  end
end

class Game_Message
  unless method_defined?(:secret_base_add)
    alias secret_base_add add
  end

  def add(text)
    SecretCodes.discover_in(text)
    secret_base_add(text)
  end
end

class Game_Interpreter
  unless method_defined?(:secret_base_303)
    alias secret_base_303 command_303
    alias secret_base_129 command_129
  end

  # Name input on actor 10 is how a code is typed. ENGAGE starts a puzzle, so
  # typing it is not enough.
  def command_303
    # A second prompt in the same run is the next word of the ENGAGE puzzle,
    # so the word before it was right.
    first = @list.index {|c| c.code == 303 }
    $game_actors[10].name = '' if @params[0] == 10 && first != @index
    return secret_base_303 unless @params[0] == 10
    secret_base_303
    name = $game_actors[10].name
    SecretCodes.discover(name) unless name == 'ENGAGE'
    secret_type_everyone if name == SecretCodes::EVERYONE
  end

  # The game's event doesn't know this code, so it is answered here. Switch 94
  # keeps the event from calling it wrong.
  def secret_type_everyone
    $game_switches[94] = true
    reason = SecretCodes.locked_reason(SecretCodes::EVERYONE)
    return secret_say(Lang.t("\\C[27]Not possible: %s.") % reason) if reason
    return unless secret_everyone
    secret_say("\\C[27]Don't go near guava trees,\nthey will hit you.\n" +
               "(just a joke, this makes most\ncharacters join)")
  end

  def secret_everyone
    warning = "\\C[27]The naCAMA secret code is from the QoL mod,\n" +
              "it is not from the base game.\nDo you want to activate it?"
    # The 2 makes Esc mean No.
    return unless secret_ask(warning, ['Yes', 'No'], 2) == 0
    secret_run(SecretCodes.everyone_commands)
    $game_player.secret_walk_faster
    true
  end

  # Clarice joining while the last puzzle word is the typed one means the
  # puzzle was solved.
  def command_129
    return if secret_already_here?
    secret_base_129
    return unless @params[0] == 27 && @params[1] == 0
    SecretCodes.discover('ENGAGE') if $game_actors[10].name == 'FUCKER'
  end

  # With the recruits in the party, the game may still offer another version of a
  # character, such as the second Sophie. Nothing happens then.
  def secret_already_here?
    id = @params[0]
    return false unless @params[1] == 0 && SecretCodes.active?(SecretCodes::EVERYONE)
    return false if SecretCodes::ACTORS.include?(id)
    name = $data_actors[id].name
    $game_party.all_members.any? {|actor| actor.name == name }
  end
end

# Applying a code runs that code's part of the game's own event, minus the
# "are you sure?" questions, so it does exactly what typing it does.
module SecretCodes
  EVENT = 21
  # The mod's own code, which the game's event doesn't have.
  EVERYONE = 'naCAMA'
  # Who the mod's code recruits: all but Nell (17), Julia (20),
  # Save-chan (24), Clarice (27) and Ivan (33), who can soft lock the game.
  ACTORS = [*1..9, *11..16, 18, 19, 21, 22, 25, 26, 28, 32, *34..37]

  class << self
    def active?(code)
      $game_system.active_codes[code] ? true : false
    end

    def apply(code, interpreter)
      $game_actors[10].name = code
      if code == EVERYONE
        interpreter.secret_everyone
      else
        interpreter.secret_run(commands(code))
      end
      $game_actors[10].name = ''
    end

    # Adds the characters and counts one cheat, like the game's own codes.
    def everyone_commands
      joins = ACTORS.map {|id| RPG::EventCommand.new(129, 0, [id, 0, false]) }
      joins + [RPG::EventCommand.new(122, 0, [14, 14, 1, 0, 1])] +
        happy_sophie_commands
    end

    # Sophie (28) would otherwise stay in her first, limping form. These are
    # the stages of her side quest, as the game's event 68 applies them, and
    # the two variables that mark the quest as over.
    def happy_sophie_commands
      level_up = [316, [0, 28, 0, 0, 18, false]]
      [[318, [0, 28, 1, 63]], [321, [28, 31]], level_up,      # recovering
       [319, [28, 1, 0]], [321, [28, 32]], level_up,          # feeling better
       [319, [28, 1, 66]],                                    # sweet girl
       [322, [28, 'CustomActor2', 3, 'CustomActor4', 6]],
       [321, [28, 33]], [318, [0, 28, 1, 64]], level_up,
       [122, [73, 73, 0, 0, 42]], [122, [72, 72, 0, 0, 2]]
      ].map {|code, params| RPG::EventCommand.new(code, 0, params) }
    end

    def commands(code)
      list = $data_common_events[EVENT].list
      start = list.index {|c| c.code == 111 && c.parameters == [4, 10, 1, code] }
      block = list[(start + 1)...closing(list, start, 412)]
      code == 'ENGAGE' ? engage_reward(block) : without_questions(block)
    end

    def closing(list, start, end_code)
      (start...list.size).find do |i|
        list[i].code == end_code && list[i].indent == list[start].indent
      end
    end

    # Keeps only what follows the last answer, which is the one that agrees.
    def without_questions(block)
      block = block.reject {|c| c.code == 117 && c.parameters == [64] }
      ask = block.index {|c| c.code == 102 }
      return block unless ask
      last = closing(block, ask, 404)
      yes = (ask...last).to_a.reverse.find do |i|
        block[i].code == 402 && block[i].indent == block[ask].indent
      end
      message = ask - 1
      message -= 1 while block[message].code == 401
      block[0...message] + block[(yes + 1)...last] + block[(last + 1)..-1]
    end

    def engage_reward(block)
      first = block.index {|c| c.code == 129 && c.parameters[0] == 27 }
      rest = block[first..-1]
      rest[0...rest.index {|c| c.code == 402 }]
    end
  end
end

class Game_Player
  # Yui's spell, which she only sells before she joins. 5 is its speed.
  def secret_walk_faster
    @move_speed = 5
  end
end

class Game_System
  def active_codes
    @active_codes ||= {}
  end
end

class Game_Interpreter
  unless method_defined?(:secret_base_122)
    alias secret_base_122 command_122
  end

  # The cheat counter (variable 14) only goes up when a code takes effect.
  def command_122
    secret_base_122
    return unless @params[0] == 14
    name = $game_actors[10].name
    name = 'ENGAGE' if name == 'FUCKER'
    $game_system.active_codes[name] = true if SecretCodes::CODES.include?(name)
  end

  # Runs commands inside this event, the way a called common event runs.
  def secret_run(list)
    child = Game_Interpreter.new(@depth + 1)
    child.setup(list + [RPG::EventCommand.new], @event_id)
    child.run
  end
end

# Ticks, and why a code can't be applied right now.
module SecretCodes
  START_ONLY = ['BLOOD', 'gH0STT', 'fl0ppy', 'naCAMA']
  CLASHING = ['gH0STT', 'fl0ppy', 'ENGAGE']

  class << self
    def ticked?(code)
      (SecretStore[:ticked] || []).include?(code)
    end

    # Returns false when the code is locked and so can't be ticked.
    def toggle(code)
      ticked = SecretStore[:ticked] || []
      if ticked.include?(code)
        SecretStore[:ticked] = ticked - [code]
      else
        return false if locked_reason(code)
        SecretStore[:ticked] = ticked + [code]
      end
      true
    end

    def to_apply
      discovered.select {|code| ticked?(code) && !locked_reason(code) }
    end

    def locked_reason(code)
      return 'active' if active?(code) || in_effect?(code)
      return 'new game only' if START_ONLY.include?(code) && $game_switches[1]
      return everyone_clash if code == EVERYONE
      CLASHING.include?(code) ? clash_reason(code) : nil
    end

    # Codes whose effect the game records itself, even in older saves.
    def in_effect?(code)
      case code
      when 'BLOOD' then $game_switches[67]
      when 'gH0STT' then $game_switches[62]
      when 'eeZZZ' then $game_variables[63] == 1
      else false
      end
    end

    # The same refusals as the game's own event (actor 27 is Clarice, 24 is
    # Save-chan, switch 62 is walking through walls).
    # The mod's own code adds neither, so only walls and gH0STT get in the way.
    def everyone_clash
      return 'you can walk through walls' if $game_switches[62]
      'clashes with gH0STT' if ticked?('gH0STT') && !active?('gH0STT')
    end

    def clash_reason(code)
      if code == 'gH0STT' && ticked?(EVERYONE) && !active?(EVERYONE)
        return Lang.t('clashes with %s') % EVERYONE
      end
      party = $game_party.members.map {|actor| actor.id }
      return 'Clarice is in the party' if code != 'ENGAGE' && party.include?(27)
      return 'Save-chan is in the party' if code != 'fl0ppy' && party.include?(24)
      return 'you can walk through walls' if code != 'gH0STT' && $game_switches[62]
      other = CLASHING.find {|c| c != code && ticked?(c) && !active?(c) }
      other && Lang.t('clashes with %s') % other
    end
  end
end

# The Nah / Sure / Write down menu, which takes the place of the event's own.
module SecretCodes
  class << self
    # Codes picked in the list, waiting to be applied by the event.
    attr_writer :pending
    # Set when a code moves the player elsewhere, which ends the menu.
    attr_accessor :left

    def take_pending
      picked = @pending || []
      @pending = nil
      picked
    end

    # The event's own code entry, without its "another code?" question.
    def write_down_commands
      list = $data_common_events[EVENT].list
      first = list.index {|c| c.code == 112 }
      stop = list.index {|c| c.code == 111 && c.parameters == [0, 92, 0] }
      list[(first + 1)...stop]
    end
  end
end

class Game_Interpreter
  unless method_defined?(:secret_base_201)
    alias secret_base_201 command_201
    alias secret_base_354 command_354
  end

  # Both endings jump to the credits (map 91) facing up (8). The credit code
  # jumps there without a direction, so it doesn't count.
  def command_201
    if @params[1] == 91 && @params[4] == 8
      SecretStore[:ending_done] = true
      SecretStore[:blood_done] = true if $game_switches[67]
    end
    SecretCodes.left = true
    secret_base_201
  end

  def command_354
    SecretCodes.left = true
    secret_base_354
  end

  def secret_menu
    ask = (@index...@list.size).find {|i| @list[i].code == 102 }
    finish = SecretCodes.closing(@list, ask, 404)
    SecretCodes.left = false
    # A new visit starts empty; a wrong code only stays to be fixed during it.
    $game_actors[10].name = ''
    secret_skip_hint
    until SecretCodes.left
      choices = ['Nah']
      choices << 'Sure' unless SecretCodes.discovered.empty?
      choices << 'Write down'
      question = "\\C[27]Do you know any... \\C[3]secret code\\C[27]?"
      case choices[secret_ask(question, choices)]
      when 'Sure' then secret_use_list
      when 'Write down' then secret_write_down
      else
        secret_say("\\C[27]Nevermind.")
        break
      end
    end
    @index = finish
  end

  # A new game says how to skip, the first five times. Switch 1 is on once the
  # story has started.
  def secret_skip_hint
    shown = SecretStore[:skip_hints].to_i
    return if $game_switches[1] || shown >= 5
    SecretStore[:skip_hints] = shown + 1
    secret_say("\\C[3]You can skip text already seen\nby holding Esc or C.")
  end

  def secret_say(text)
    wait_for_message
    $game_message.background = 0
    $game_message.position = 2
    $game_message.add(text)
    wait_for_message
  end

  def secret_ask(text, choices, cancel = 0)
    wait_for_message
    $game_message.face_name = ''
    $game_message.background = 0
    $game_message.position = 2
    $game_message.add(text)
    setup_choices([choices, cancel])
    wait_for_message
    @branch[@indent]
  end

  # Empties the name box after a real code, whether it worked or was refused, and
  # leaves a wrong one there to be corrected.
  def secret_write_down
    count = $game_variables[14]
    secret_run(SecretCodes.write_down_commands)
    known = SecretCodes::CODES.include?($game_actors[10].name)
    $game_actors[10].name = '' if known || $game_variables[14] > count
  end

  def secret_use_list
    SceneManager.call(Scene_SecretCodes)
    Fiber.yield
    SecretCodes.take_pending.each {|code| SecretCodes.apply(code, self) }
  end
end

class Window_SecretCodes < Window_Selectable
  def initialize(y)
    super(0, y, Graphics.width, Graphics.height - y)
    refresh
    select(0)
    activate
  end

  def item_max
    SecretCodes.rows.size + 1
  end

  def code_at(index)
    SecretCodes.rows[index]
  end

  def apply_row?(index)
    index == SecretCodes.rows.size
  end

  def current_item_enabled?
    return true if apply_row?(index)
    code = code_at(index)
    code && !SecretCodes.locked_reason(code) ? true : false
  end

  def draw_item(index)
    rect = item_rect_for_text(index)
    code = code_at(index)
    change_color(normal_color)
    return draw_text(rect, 'Apply', 1) if apply_row?(index)
    return draw_text(rect.x + 34, rect.y, 90, line_height, '??????') unless code
    reason = SecretCodes.locked_reason(code)
    change_color(normal_color, !reason)
    box = reason == 'active' || SecretCodes.ticked?(code) ? '[x]' : '[ ]'
    tag = reason if reason == 'active' || reason == 'new game only'
    draw_text(rect.x, rect.y, 32, line_height, box)
    draw_text(rect.x + 34, rect.y, 90, line_height, code)
    width = rect.width - 126 - (tag ? 130 : 0)
    draw_text(rect.x + 126, rect.y, width, line_height, SecretCodes.description(code))
    draw_text(rect, tag, 2) if tag
  end

  def update_help
    code = code_at(index)
    return @help_window.set_text('Use the ticked codes.') if apply_row?(index)
    return @help_window.set_text('Not discovered yet.') unless code
    lines = [Lang.t(SecretCodes.description(code))]
    reason = SecretCodes.locked_reason(code)
    lines << Lang.t('Locked: %s') % Lang.t(reason) if reason
    @help_window.set_text(lines.join("\n"))
  end
end

class Scene_SecretCodes < Scene_MenuBase
  attr_reader :list, :help

  def start
    super
    @help = Window_Help.new(2)
    @list = Window_SecretCodes.new(@help.height)
    @list.help_window = @help
    @list.set_handler(:ok, method(:on_ok))
    @list.set_handler(:cancel, method(:return_scene))
    @list.update_help
  end

  def on_ok
    if @list.apply_row?(@list.index)
      SecretCodes.pending = SecretCodes.to_apply
      return return_scene
    end
    code = @list.code_at(@list.index)
    SecretCodes.toggle(code) if code
    @list.refresh
    @list.update_help
    @list.activate
  end
end

module SecretCodes
  # The rows of the list: discovered codes, then one nil for each code still
  # unknown once an ending has been reached in BLOOD mode.
  def self.rows
    known = discovered
    SecretStore[:blood_done] ? known + [nil] * (CODES.size - known.size) : known
  end

  def self.description(code)
    LIST.assoc(code)[1]
  end
end

# Which messages have ever been on screen, in any save. Each is kept as four
# bytes of its text's checksum, added to the file the first time it shows.
module SeenMessages
  class << self
    attr_writer :path

    def path
      @path || 'SeenMessages.dat'
    end

    def reload
      @seen = nil
    end

    # Notes the message, and says whether it had been shown before.
    def see(text)
      key = Zlib.crc32(text)
      return true if seen[key]
      seen[key] = true
      File.open(path, 'ab') {|f| f.write([key].pack('N')) }
      false
    end

    def seen
      @seen ||= read
    end

    def read
      keys = {}
      return keys unless File.exist?(path)
      File.open(path, 'rb') {|f| f.read }.unpack('N*').each {|key| keys[key] = true }
      keys
    end
  end
end

# Holding Esc runs through conversations as if Z were being
# mashed, but stops at a message never seen before. Choices and number or name
# entry still wait, since they don't use these two methods.
class Window_Message
  unless method_defined?(:secret_base_show_fast)
    alias secret_base_show_fast update_show_fast
    alias secret_base_text process_all_text
  end

  def process_all_text
    @secret_new = !SeenMessages.see($game_message.all_text)
    secret_base_text
  end

  # press? reads the keyboard only, so holding right click does nothing.
  def secret_skipping?
    !@secret_new && (Input.press?(:B) || SecretKeyboard.c_held?)
  end

  def update_show_fast
    @show_fast = true if secret_skipping?
    secret_base_show_fast
  end

  def input_pause
    self.pause = true
    frames = 0
    begin
      Fiber.yield
      frames += 1
    end until secret_skipping? ||
              (frames >= 10 && (Input.trigger?(:B) || Input.trigger?(:C)))
    Input.update
    self.pause = false
  end
end

# Typing codes on the real keyboard.
class SecretKeyboard
  ASYNC  = Win32API.new('user32', 'GetAsyncKeyState', 'i', 'i')
  TOGGLE = Win32API.new('user32', 'GetKeyState', 'i', 'i')
  WINDOW = Win32API.new('user32', 'GetActiveWindow', '', 'l')
  BACK = 8
  ENTER = 13
  SHIFT = 16
  CAPS_LOCK = 20

  # Under Proton, GetKeyState can miss a Caps Lock set before the game started
  # until a key is pressed. Linux's keyboard lights are always right. Windows
  # has no such files, and there GetKeyState is used.
  LIGHTS = 'Z:/sys/class/leds/*capslock/brightness'

  class << self
    attr_writer :lights

    # The C key, which the game gives no button of its own.
    def c_held?
      WINDOW.call != 0 && ASYNC.call(0x43) & 0x8000 != 0
    end

    def caps_lock?
      files = Dir.glob(@lights || LIGHTS)
      return TOGGLE.call(CAPS_LOCK) & 1 == 1 if files.empty?
      files.any? {|file| File.read(file).to_i > 0 }
    rescue SystemCallError
      TOGGLE.call(CAPS_LOCK) & 1 == 1
    end
  end

  ARROWS = [37, 38, 39, 40]
  CHARS = {}
  (65..90).each {|code| CHARS[code] = code.chr.downcase }
  (0..9).each {|n| CHARS[48 + n] = CHARS[96 + n] = n.to_s }
  KEYS = CHARS.keys + ARROWS + [BACK, ENTER, SHIFT]

  attr_reader :pressed, :held

  def initialize
    @down = scan
    @pressed = @held = []
  end

  # pressed: keys that went down this frame. held: down now or last frame.
  def update
    before = @down
    @down = scan
    @pressed = @down - before
    @held = @down | before
  end

  def char(code)
    letter = CHARS[code]
    return nil unless letter
    capital = SecretKeyboard.caps_lock? ^ @down.include?(SHIFT)
    capital ? letter.upcase : letter
  end

  def scan
    return [] if WINDOW.call == 0
    KEYS.select {|code| ASYNC.call(code) & 0x8000 != 0 }
  end
end

class Window_NameEdit
  # Actor 10 is the stand-in whose "name" is the code being entered.
  def secret_code?
    @actor.id == 10
  end
end

class Window_NameInput
  unless method_defined?(:secret_base_initialize)
    alias secret_base_initialize initialize
    alias secret_base_update update
    alias secret_base_cursor_move process_cursor_move
    alias secret_base_handling process_handling
  end

  def initialize(edit_window)
    @keyboard = SecretKeyboard.new if edit_window.secret_code?
    secret_base_initialize(edit_window)
  end

  def update
    secret_type if @keyboard && active && open?
    secret_base_update
  end

  def process_cursor_move
    secret_base_cursor_move unless @secret_busy
  end

  def process_handling
    secret_base_handling unless @secret_busy
  end

  # Z, X, Shift and the like are also game buttons, so the grid ignores the
  # buttons while they are down. Enter confirms a typed word; after the arrows
  # have been used it picks the highlighted letter as before.
  def secret_type
    @keyboard.update
    held = @keyboard.held
    @secret_typed = false unless (held & SecretKeyboard::ARROWS).empty?
    @keyboard.pressed.each do |code|
      letter = @keyboard.char(code)
      if letter
        @edit_window.add(letter)
        @secret_typed = true
      elsif code == SecretKeyboard::BACK
        @edit_window.back
        @secret_typed = true
      end
    end
    typing = SecretKeyboard::CHARS.keys +
             [SecretKeyboard::BACK, SecretKeyboard::SHIFT]
    typing << SecretKeyboard::ENTER if @secret_typed
    @secret_busy = !(held & typing).empty?
    enter = @keyboard.pressed.include?(SecretKeyboard::ENTER)
    on_name_ok if enter && @secret_typed
  end
end

# T and P together on the map use Yui's teleport without opening the menu.
class Scene_Map
  TELEPORT_ACTOR = 18
  TELEPORT_SKILL = 148
  TELEPORT_EVENT = 55 # asks where to go and applies the game's own rules

  unless method_defined?(:teleport_base_update)
    alias teleport_base_update update
  end

  def update
    teleport_base_update
    update_teleport_keys
  end

  def update_teleport_keys
    down = [?T, ?P].all? do |key|
      SecretKeyboard::ASYNC.call(key.ord) & 0x8000 != 0
    end
    pressed = down && !@teleport_down
    @teleport_down = down
    use_teleport if pressed && SecretKeyboard::WINDOW.call != 0
  end

  def use_teleport
    return if $game_map.interpreter.running? || $game_message.busy?
    return unless $game_party.members.any? {|a| a.id == TELEPORT_ACTOR }
    yui = $game_actors[TELEPORT_ACTOR]
    skill = $data_skills[TELEPORT_SKILL]
    return unless yui.skill_learn?(skill) && yui.usable?(skill)
    yui.pay_skill_cost(skill)
    $game_temp.reserve_common_event(TELEPORT_EVENT)
  end
end

# The endings reached, and the title screen list of them.
module Endings
  # The game's own numbers and names; #9's name comes from the wiki.
  NAMES = {
    1 => "DON'T IGNORE ME",
    2 => 'Julia',
    3 => 'Demonpact: Zack',
    4 => 'Sack boy',
    5 => 'Corrupted',
    6 => "It didn't matter in the end",
    7 => 'Marionette',
    8 => 'See you again',
    9 => 'One step left',
    10 => "That's about it"
  }

  # Ending #9 is meeting Clarice, which needs Graphics/Battlers/Clarice.png.
  # It shows no title, so her first words mark it.
  MEETING = 'I wonder what image you put here'

  class << self
    def finished
      NAMES.keys & (SecretStore[:endings] || [])
    end

    # An ending announces itself with a line that starts "Ending #4:".
    def record_in(text)
      number = text.include?(MEETING) ? 9 : text[/\AEnding #(\d+):/, 1].to_i
      return unless NAMES[number]
      SecretStore[:endings] = finished | [number]
      SecretStore[:ending_done] = true
      SecretStore[:blood_done] = true if $game_switches[67]
    end

    def rows
      NAMES.keys.map do |n|
        done = finished.include?(n)
        next unless done || SecretStore[:blood_done]
        "##{n}  #{done ? Lang.t(NAMES[n]) : '??????'}"
      end.compact
    end
  end
end

class Game_Message
  unless method_defined?(:endings_base_add)
    alias endings_base_add add
  end

  def add(text)
    Endings.record_in(text)
    endings_base_add(text)
  end
end

class Window_TitleCommand
  unless method_defined?(:endings_base_command_list)
    alias endings_base_command_list make_command_list
  end

  def make_command_list
    endings_base_command_list
    return if Endings.finished.empty?
    add_command('Endings', :endings)
    @list.insert(-2, @list.pop) # keep Shutdown last
  end
end

class Scene_Title
  unless method_defined?(:endings_base_command_window)
    alias endings_base_command_window create_command_window
  end

  def create_command_window
    endings_base_command_window
    return if Endings.finished.empty?
    @command_window.set_handler(:endings, method(:command_endings))
  end

  def command_endings
    close_command_window
    SceneManager.call(Scene_Endings)
  end
end

class Window_Endings < Window_Selectable
  def initialize
    super(0, 0, Graphics.width, Graphics.height)
    refresh
    select(0)
    activate
  end

  def item_max
    Endings.rows.size
  end

  def draw_item(index)
    draw_text(item_rect_for_text(index), Endings.rows[index])
  end
end

class Scene_Endings < Scene_MenuBase
  attr_reader :list

  def start
    super
    @list = Window_Endings.new
    @list.set_handler(:ok, method(:return_scene))
    @list.set_handler(:cancel, method(:return_scene))
  end
end

#==============================================================================
# 33 save slots
#==============================================================================
module DataManager
  def self.savefile_max
    33
  end
end

#==============================================================================
# Conversation log: L or middle click shows what has been said
#==============================================================================
module ChatLog
  KEYS = [76, 4]   # L, middle mouse button
  MAX_LINES = 300  # the window draws them all onto one tall bitmap

  class << self
    def add(lines)
      lines = lines.reject {|line| line.empty? } # '' separates messages
      return if lines.empty?
      log = $game_system.chat_log
      log << '' unless log.empty?
      log.concat(lines)
      log.shift(log.size - MAX_LINES) if log.size > MAX_LINES
    end

    # Takes converted message text and keeps only the colour codes, repeating
    # the colour in use at the start of each new line.
    def clean(text)
      colour = nil
      text.split("\n").map do |line|
        kept = line.gsub(/\e([A-Za-z]+(\[[^\]]*\])?|[^A-Za-z])/) do |code|
          code =~ /\A\eC\[/i ? code : ''
        end
        start = colour
        kept.scan(/\eC\[(\d+)\]/i) {|n| colour = n[0] == '0' ? nil : n[0] }
        kept = "\eC[#{start}]#{kept}" if start && !kept.start_with?("\eC")
        kept.tr("\e", '\\')
      end
    end

    # True on the frame the log key goes down.
    def key_pressed?
      down = SecretKeyboard::WINDOW.call != 0 && KEYS.any? do |key|
        SecretKeyboard::ASYNC.call(key) & 0x8000 != 0
      end
      pressed = down && !@down
      @down = down
      pressed
    end

    # Holds the game still until the log is closed.
    def show
      window = Window_ChatLog.new
      loop do
        Graphics.update
        Input.update
        window.update
        break if key_pressed? || Input.trigger?(:B)
      end
      window.dispose
      Input.update # so the closing press does nothing else
    end
  end
end

class Game_System
  def chat_log
    @chat_log ||= []
  end
end

class Window_Message
  unless method_defined?(:log_base_text)
    alias log_base_text process_all_text
  end

  def process_all_text
    ChatLog.add(ChatLog.clean(convert_escape_characters($game_message.all_text)))
    log_base_text
  end
end

class Window_ChoiceList
  unless method_defined?(:log_base_ok)
    alias log_base_ok call_ok_handler
    alias log_base_cancel call_cancel_handler
  end

  def call_ok_handler
    log_choice(index)
    log_base_ok
  end

  def call_cancel_handler
    log_choice($game_message.choice_cancel_type - 1)
    log_base_cancel
  end

  def log_choice(number)
    choice = $game_message.choices[number]
    ChatLog.add(["> #{choice}"]) if choice
  end
end

class Window_ChatLog < Window_Selectable
  class << self
    attr_accessor :last
  end

  def initialize
    @lines = $game_system.chat_log
    @lines = ['Nothing has been said yet.'] if @lines.empty?
    super(0, 0, Graphics.width, Graphics.height)
    self.z = 1000
    create_contents # tall enough for every line
    refresh
    select(@lines.size - 1) # start at the latest line
    activate
    Window_ChatLog.last = self
  end

  def item_max
    @lines ? @lines.size : 0
  end

  # The rows of the message that a row belongs to.
  def message_at(row)
    row -= 1 while row > 0 && @lines[row] == ''
    first = last = row
    first -= 1 while first > 0 && @lines[first - 1] != ''
    last += 1 while last < item_max - 1 && @lines[last + 1] != ''
    first..last
  end

  # Up and down move a whole message at a time.
  def cursor_up(wrap = false)
    first = message_at(index).first
    select(message_at(first - 1).first) if first > 0
  end

  def cursor_down(wrap = false)
    last = message_at(index).last
    select(last + 2) if last + 2 < item_max
  end

  def update_cursor
    return cursor_rect.empty if index.nil? || index < 0
    rows = message_at(index)
    # Bottom first, so a message taller than the screen shows its start.
    self.bottom_row = rows.last if rows.last > bottom_row
    self.top_row = rows.first if rows.first < top_row
    rect = item_rect(rows.first)
    rect.height *= rows.last - rows.first + 1
    cursor_rect.set(rect)
  end

  def draw_item(index)
    rect = item_rect_for_text(index)
    draw_text_ex(rect.x, rect.y, @lines[index])
  end
end

class Scene_Base
  unless method_defined?(:log_base_update_basic)
    alias log_base_update_basic update_basic
  end

  # Only the map: not battles, and typing an L in a name box stays a letter.
  def update_basic
    log_base_update_basic
    return unless is_a?(Scene_Map)
    ChatLog.show if ChatLog.key_pressed?
  end
end

#==============================================================================
# Hints about the mod, added to the game's own scenes
#==============================================================================
module Hints
  # anchor: the start of a line in the scene. The hint is a new message box
  # before or after the box holding that line.
  LIST = [
    { :anchor => 'Thats it, go to book 6.', :place => :before,
      :lines => ['\C[3]Book:\C[0]',
                 'You can also click to walk, and turn on',
                 '\C[3]Caps Lock\C[0] to always dash. On the map, press',
                 '\C[3]L\C[0] or middle click to read what was said.'] },
    { :anchor => "That's it. Go to book 8.", :place => :before,
      :lines => ['\C[3]Book:\C[0]',
                 "To see an enemy's status effects in a fight,",
                 'point your mouse at it. The number shows the',
                 'turns left.'] },
    { :anchor => 'Yui has learned "TELEPORT"', :place => :after,
      :lines => ['Press \C[3]T\C[0] and \C[3]P\C[0] together on the map',
                 'to teleport without opening the menu.'] },
  ]

  class << self
    # Returns a copy with the hints in; the game's own list stays as it was.
    def add(list)
      LIST.inject(list) {|result, hint| insert(result, hint) }
    end

    def insert(list, hint)
      found = list.index do |c|
        c.code == 401 && c.parameters[0].start_with?(hint[:anchor])
      end
      return list unless found
      start = found
      start -= 1 while list[start].code == 401
      at = start
      if hint[:place] == :after
        at = found
        at += 1 while list[at] && list[at].code == 401
      end
      box = list[start] # the hint looks like the box it sits next to
      added = [command(101, box.indent, box.parameters.dup)]
      added += hint[:lines].map {|line| command(401, box.indent, [line]) }
      list[0...at] + added + list[at..-1]
    end

    def command(code, indent, parameters)
      RPG::EventCommand.new(code, indent, parameters)
    end
  end
end

class Game_Interpreter
  unless method_defined?(:hints_base_setup)
    alias hints_base_setup setup
  end

  def setup(list, event_id = 0)
    hints_base_setup(Hints.add(list), event_id)
  end
end
