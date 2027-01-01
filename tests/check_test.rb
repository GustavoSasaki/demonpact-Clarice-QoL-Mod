require 'minitest/autorun'
require 'tmpdir'
require_relative '../tools/lang/check'

class CheckTest < Minitest::Test
  def setup
    @dir = Dir.mktmpdir
    Dir.mkdir(File.join(@dir, 'es'))
  end

  def teardown
    FileUtils.remove_entry(@dir)
  end

  def line(english, translation)
    [Pack.id(Pack.unescape(english)), english, translation].join(";;;")
  end

  def problems(*lines)
    File.write(File.join(@dir, 'es', 'a.txt'), lines.join("\n"), :encoding => 'UTF-8')
    LangCheck.problems(@dir)
  end

  def test_good_lines_and_untranslated_lines_pass
    assert_equal [], problems('# note', line('\C[3]Hi, \N[1].<br>%s!', '\C[3]Hola, \N[1]. %s!'),
                              line('Bye', ''))
  end

  def test_a_missing_separator_is_reported_with_file_and_line
    assert_equal ['es/a.txt:2: needs an ID, the English and the translation, separated by ;;;'],
                 problems('# note', 'abc Hello Hola')
  end

  def test_a_lost_code_is_reported
    assert_equal ['es/a.txt:1: the translation must keep \C[3] \N[1]'],
                 problems(line('\C[3]Hi \N[1]', 'Hola'))
    assert_equal ['es/a.txt:1: the translation must keep %s'], problems(line('%s wins', 'gana'))
  end

  def test_an_id_that_does_not_match_its_english_is_reported
    assert_equal ['es/a.txt:1: the ID does not match the English; do not edit either'],
                 problems("00000000;;;Hi;;;Hola")
  end

  def test_progress_counts_translated_lines
    problems(line('a', 'x'), line('b', ''), line('c', ''), line('d', ''))
    assert_equal({ 'es' => 25 }, LangCheck.progress(@dir))
  end
end
