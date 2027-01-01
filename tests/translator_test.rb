require 'minitest/autorun'
require 'json'
require 'open3'

# The translator page's file handling, run with Node when it is installed.
class TranslatorTest < Minitest::Test
  PAGE = File.expand_path('../Languages/translator.html', __dir__)

  def run_js(code)
    skip 'Node is not installed' unless system('node', '-v', :out => File::NULL, :err => File::NULL)
    logic = File.read(PAGE, :encoding => 'UTF-8')[%r{<script id="logic">(.*?)</script>}m, 1]
    out, status = Open3.capture2('node', '-', :stdin_data => "#{logic}\nconsole.log(JSON.stringify(#{code}))")
    assert status.success?
    JSON.parse(out.force_encoding('UTF-8'))
  end

  FILE = "# Troops: A\r\naa;;;Wink ;;;;\r\nbb;;;Hi<br>\\C[3]you\\C[0];;;\r\n"

  def test_saving_an_untouched_file_changes_nothing
    assert_equal FILE, run_js("save(parse(#{FILE.to_json}))")
  end

  def test_a_typed_translation_is_saved_with_its_line_breaks
    saved = run_js("(() => { const f = parse(#{FILE.to_json}); setTranslation(f.rows[2], 'Hola\\nt\u00fa'); return save(f) })()")
    assert_equal FILE.sub("\\C[0];;;\r\n", "\\C[0];;;Hola<br>t\u00fa\r\n"), saved
  end

  def test_lost_codes_and_separators_are_reported
    assert_equal ['Keep \C[3] %s \C[0]'], run_js(%q{problems('\\\\C[3]%s\\\\C[0]', 'hola')})
    assert_equal ['Do not use ;;; or start with ;'], run_js("problems('a', ';x')")
    assert_equal [], run_js(%q{problems('\\\\C[3]a', '\\\\c[3]b')})
    assert_equal [], run_js("problems('%s', '')")
  end

  def test_speaker_names_are_added_to_empty_translations_only
    file = 'a;;;\C[2]Commander:\C[0]<br>Go.<br>\C[1]\N[20]:\C[0] No.;;;' + "\n" +
           'b;;;\C[2]Nell:\C[0]<br>Hi;;;kept' + "\n" + 'c;;;Yes;;;'
    rows = run_js("(() => { const f = parse(#{file.to_json}); addNames(f); return f.rows.map(r => r.translation) })()")
    assert_equal ['\C[2]Commander:\C[0]<br>\C[1]\N[20]:\C[0] ', 'kept', ''], rows
  end

  def test_a_line_with_only_the_names_is_saved_as_untranslated
    file = 'a;;;\C[2]Commander:\C[0]<br>Go.;;;'
    assert_equal file, run_js("(() => { const f = parse(#{file.to_json}); addNames(f); return save(f) })()")
    typed = "(() => { const f = parse(#{file.to_json}); addNames(f); " \
            "setTranslation(f.rows[0], f.rows[0].translation.replace('<br>', '\\n') + 'Ve.'); return save(f) })()"
    assert_equal file + '\C[2]Commander:\C[0]<br>Ve.', run_js(typed)
  end
end
