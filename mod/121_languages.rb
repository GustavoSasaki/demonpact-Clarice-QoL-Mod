# encoding: utf-8
#==============================================================================
# Translations
#
# Each folder in Languages/ is a language pack. Its .txt files hold one text a
# line: ID, English and translation, separated by ;;;. Only the ID (the CRC32
# of the English) and the translation are read. Text is translated as it is
# read or drawn, so saves and event data stay in English.
#==============================================================================

module Lang
  ESCAPE = /\e(?:[A-Za-z](?:\[\d+\])?|.)/
  CJK = '\p{Han}\p{Hiragana}\p{Katakana}\u3000-\u303F\uFF00-\uFFEF'
  TOKEN = /\e(?:[A-Za-z](?:\[\d+\])?|.)|[ ]+|[#{CJK}]|[^ \e#{CJK}]+/
  # Marks which must not start a line.
  CLOSING = /\A[、。，．！？」』）ー…]/

  class << self
    attr_writer :dir, :saved_path
    attr_reader :code

    def dir
      @dir || 'Languages'
    end

    def saved_path
      @saved_path || 'Language.txt'
    end

    # [folder, name] of the languages on offer: packs with something translated,
    # and English, which the game is written in. Nothing if that is all.
    def available
      return [] unless File.directory?(dir)
      codes = Dir.entries(dir).select do |code|
        code != 'en' && File.file?(File.join(dir, code, 'info.txt')) &&
          translated?(code)
      end
      return [] if codes.empty?
      (codes + ['en']).sort.map do |code|
        [code, info(code)['name'] || (code == 'en' ? 'English' : code)]
      end
    end

    def choose(code)
      use(code)
      File.open(saved_path, 'w') {|f| f.write(code.to_s) }
    end

    def start
      code = File.exist?(saved_path) ? File.read(saved_path).strip : ''
      use(code.empty? || !File.directory?(File.join(dir, code)) ? nil : code)
    end

    def use(code)
      @code = code
      @all, @maps = {}, {}
      load_packs(code) if code
      translate_constants
      set_font(code && info(code)['font'])
    end

    # The translation of a text, or the text itself. Line ends are kept.
    def t(text)
      return text unless @code && text.is_a?(String) && !text.empty?
      body = text.sub(/\n+\z/, '')
      key = '%08x' % Zlib.crc32(body)
      map = $game_map && @maps[$game_map.map_id]
      found = (map && map[key]) || @all[key]
      found ? found + text[body.size..-1] : text
    end

    # Breaks lines wider than width. The block measures a piece of text.
    def wrap(text, width)
      lines = text.split("\n", -1).map do |line|
        rows, row = [], ''
        line.scan(TOKEN) do |token|
          visible = (row + token).gsub(ESCAPE, '').rstrip
          full = yield(visible) > width && !row.gsub(ESCAPE, '').strip.empty?
          if full && token !~ ESCAPE && token.strip != ''
            # A closing mark takes the character before it to the next line.
            carried = token =~ CLOSING ? row[-1] : ''
            rows << row[0, row.size - carried.size].rstrip
            row = carried
          end
          row << token
        end
        (rows << row).join("\n")
      end
      lines.join("\n")
    end

    private

    # Remembered, as blank packs are long to read through.
    def translated?(code)
      folder = File.join(dir, code)
      @translated ||= {}
      return @translated[folder] if @translated.key?(folder)
      @translated[folder] = Dir.entries(folder).any? do |file|
        file =~ /\.txt\z/ && file != 'info.txt' &&
          read(File.join(folder, file)).any? {|_, _, text| text && !text.empty? }
      end
    end

    def read(path)
      File.open(path, 'r:BOM|UTF-8') {|f| f.read }.split(/\r?\n/)
          .reject {|line| line.empty? || line[0] == '#' }
          .map {|line| line.split(/;;;(?!;)/, -1) }
    end

    def info(code)
      path = File.join(dir, code, 'info.txt')
      return {} unless File.exist?(path)
      pairs = read(path).map {|key, value| [key, value.to_s.strip] }
      Hash[pairs.reject {|pair| pair[1].empty? }]
    end

    def load_packs(code)
      folder = File.join(dir, code)
      return unless File.directory?(folder)
      Dir.entries(folder).sort.each do |file|
        next unless file =~ /\.txt\z/ && file != 'info.txt'
        table = {}
        read(File.join(folder, file)).each do |id, _, translation|
          next if translation.nil? || translation.empty?
          table[id] = translation.gsub('<br>', "\n")
        end
        @maps[$1.to_i] = table if file =~ /\AMap(\d+)\.txt\z/
        table.each {|id, translation| @all[id] ||= translation }
      end
    end

    # Battle and shop messages are constants, filled in with names later.
    def translate_constants
      return unless defined?(Vocab)
      @english ||= Hash[Vocab.constants.map {|n| [n, Vocab.const_get(n)] }
                             .select {|pair| pair[1].is_a?(String) }]
      @english.each do |name, text|
        Vocab.send(:remove_const, name)
        Vocab.const_set(name, t(text))
      end
    end

    def set_font(name)
      return unless defined?(Font)
      @font ||= Array(Font.default_name)
      Font.default_name = name ? [name] + @font : @font
    end
  end
end

class Window_Base
  unless method_defined?(:lang_base_convert)
    alias lang_base_convert convert_escape_characters
  end

  # Every message, choice and description passes through here.
  def convert_escape_characters(text)
    translated = Lang.t(text)
    result = lang_base_convert(translated)
    width = translated != text && lang_wrap_width
    return result unless width
    Lang.wrap(result, width) {|piece| text_size(piece).width }
  end

  # Only windows of running text wrap.
  def lang_wrap_width
    nil
  end
end

class Window_Message
  def lang_wrap_width
    contents.width - new_line_x
  end
end

class Window_ScrollText
  def lang_wrap_width
    contents.width
  end
end

class Window_ChoiceList
  def max_choice_width
    $game_message.choices.collect {|s| text_size(Lang.t(s)).width }.max
  end
end

class Bitmap
  unless method_defined?(:lang_base_draw_text)
    alias lang_base_draw_text draw_text
  end

  # Takes (rect, text, align) or (x, y, width, height, text, align).
  def draw_text(*args)
    at = args[0].is_a?(Rect) ? 1 : 4
    args[at] = Lang.t(args[at]) if args[at].is_a?(String)
    lang_base_draw_text(*args)
  end
end

# Database words are translated as they are read.
[[RPG::BaseItem, [:name, :description]],
 [RPG::Skill, [:message1, :message2]],
 [RPG::State, [:message1, :message2, :message3, :message4]]].each do |type, fields|
  fields.each do |field|
    base = "lang_base_#{field}"
    next if type.method_defined?(base)
    type.send(:alias_method, base, field)
    type.send(:define_method, field) { Lang.t(send(base)) }
  end
end

# Character names stay as they are.
class RPG::Actor
  def name
    @name
  end
end

class Game_Actor
  unless method_defined?(:lang_base_nickname)
    alias lang_base_nickname nickname
  end

  def nickname
    Lang.t(lang_base_nickname)
  end
end

# The title screen's Language entry. It is hidden when there are no packs.
class Window_TitleCommand
  unless method_defined?(:lang_base_command_list)
    alias lang_base_command_list make_command_list
  end

  def make_command_list
    lang_base_command_list
    return if Lang.available.empty?
    add_command('Language', :language)
    @list.insert(-2, @list.pop) # keep Shutdown last
  end

  # The game centres the menu low, where added entries run to the screen's edge.
  # Its bottom stays put instead, and it grows upwards.
  def update_placement
    self.x = (Graphics.width - width) / 2 + 180
    self.y = Graphics.height - height - 26
  end
end

class Scene_Title
  unless method_defined?(:lang_base_command_window)
    alias lang_base_command_window create_command_window
  end

  def create_command_window
    lang_base_command_window
    return if Lang.available.empty?
    @command_window.set_handler(:language, method(:command_language))
  end

  def command_language
    close_command_window
    SceneManager.call(Scene_Languages)
  end
end

class Window_Languages < Window_Selectable
  def initialize
    @languages = Lang.available
    super(0, 0, Graphics.width, Graphics.height)
    refresh
    select(@languages.map {|code, _| code }.index(Lang.code) || 0)
    activate
  end

  def item_max
    @languages ? @languages.size : 0
  end

  def code
    @languages[index][0]
  end

  def draw_item(index)
    draw_text(item_rect_for_text(index), @languages[index][1])
  end
end

class Scene_Languages < Scene_MenuBase
  attr_reader :list

  def start
    super
    @list = Window_Languages.new
    @list.set_handler(:ok, method(:on_ok))
    @list.set_handler(:cancel, method(:return_scene))
  end

  def on_ok
    Lang.choose(@list.code)
    return_scene
  end
end

Lang.start
