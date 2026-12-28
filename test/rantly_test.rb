# frozen_string_literal: true

require 'test_helper'
require 'rantly/minitest_extensions'

module RantlyTest
end

describe Rantly::Property do
  before do
    Rantly.gen.reset
  end

  it 'fail test generation' do
    print "\n### TESTING A FAILING CASE, do not get scared"
    assert_raises(Rantly::TooManyTries) do
      property_of { guard range(0, 1).negative? }.check
    end
  end

  # call

  it 'call Symbol as method call (no arg)' do
    property_of { call(:integer) }.check { |i| i.is_a?(Integer) }
  end

  it 'call Symbol as method call (with arg)' do
    property_of do
      n = range(0, 100)
      [n, call(:integer, n)]
    end.check do |(n, i)|
      assert n.abs >= i.abs
    end
  end

  it 'call Array by calling first element as method, the rest as args' do
    assert_raises(RuntimeError) do
      Rantly.gen.value do
        call []
      end
    end
    property_of do
      i = integer
      [i, call(choose([:literal, i], [:range, i, i]))]
    end.check do |(a, b)|
      assert_equal a, b
    end
  end

  it 'call Proc with generator.instance_eval' do
    property_of do
      call proc { true }
    end.check do |o|
      assert_equal true, o
    end
    property_of do
      i0 = range(0, 100)
      i1 = call proc {
        range(i0 + 1, i0 + 100)
      }
      [i0, i1]
    end.check do |(i0, i1)|
      assert i0.is_a?(Integer) && i1.is_a?(Integer)
      assert i1 > i0
      assert i1 <= (i0 + 100)
    end
  end

  it 'raise if calling on any other value' do
    assert_raises(RuntimeError) do
      Rantly.gen.call 0
    end
  end

  # branch

  it 'branch by Rantly#calling one of the args' do
    property_of do
      branch :integer, :integer, :integer
    end.check do |o|
      assert o.is_a?(Integer)
    end
    property_of do
      sized(10) { branch :integer, :string }
    end.check do |o|
      assert o.is_a?(Integer) || o.is_a?(String)
    end
  end

  # choose

  it 'choose a value from args ' do
    property_of do
      choose
    end.check do |o|
      assert_nil o
    end
    property_of do
      choose 1
    end.check do |o|
      assert_equal 1, o
    end
    property_of do
      choose 1, 2
    end.check do |o|
      assert [1, 2].include? o
    end
    property_of do
      arr = sized(10) { array { integer } }
      choose(*arr)
    end.check do |o|
      assert o.is_a?(Integer)
    end
    property_of do
      # array of array of ints
      arr = sized(10) { array { array { integer } } }
      # choose an array from an array of arrays of ints
      choose(*arr)
    end.check do |arr|
      assert arr.is_a?(Array)
      assert arr.all? { |o| o.is_a?(Integer) }
    end
  end

  # freq

  it 'not pick an element with 0 frequency' do
    property_of do
      sized(10) do
        array { freq([0, :string], [1, :integer]) }
      end
    end.check do |arr|
      assert arr.all? { |o| o.is_a?(Integer) }
    end
  end

  it 'handle degenerate freq pairs' do
    assert_raises(RuntimeError) do
      Rantly.gen.value do
        freq
      end
    end
    property_of do
      i = integer
      [i, freq([:literal, i])]
    end.check do |(a, b)|
      assert_equal a, b
    end
  end

  # seed

  it 'reproduces generated values when Rantly.seed is set' do
    Rantly.seed = 12_345
    assert_equal 12_345, Rantly.seed

    first_run = []
    prop = property_of { [integer, string] }
    prop.check(20) { |v| first_run << v }
    assert_equal 12_345, prop.seed

    second_run = []
    property_of { [integer, string] }.check(20) { |v| second_run << v }
    assert_equal first_run, second_run

    Rantly.seed = 12_345
    direct_first = Rantly(5) { [integer, string] }
    Rantly.seed = 12_345
    direct_second = Rantly(5) { [integer, string] }
    assert_equal direct_first, direct_second
  ensure
    Rantly.seed = nil
  end

  it 'reads RANTLY_SEED from the environment and lets Rantly.seed override it' do
    previous_env = ENV.fetch('RANTLY_SEED', nil)
    ENV['RANTLY_SEED'] = '6789'
    assert_equal 6789, Rantly.seed

    first_run = []
    property_of { [integer, string] }.check(20) { |v| first_run << v }

    second_run = []
    property_of { [integer, string] }.check(20) { |v| second_run << v }
    assert_equal first_run, second_run

    Rantly.seed = 4321
    assert_equal 4321, Rantly.seed

    Rantly.seed = nil
    assert_equal 6789, Rantly.seed
  ensure
    Rantly.seed = nil
    ENV['RANTLY_SEED'] = previous_env
  end

  it 'reports the seed on failure so the failing input can be reproduced' do
    prop = property_of { range(0, 1000) }
    err = assert_raises(Minitest::Assertion) do
      prop.check(50) { |n| assert n < 500 }
    end
    assert_match(/seed: #{prop.seed}/, err.message)

    Rantly.seed = prop.seed
    reproduced_prop = property_of { range(0, 1000) }
    assert_raises(Minitest::Assertion) do
      reproduced_prop.check(50) { |n| assert n < 500 }
    end
    assert_equal prop.failed_data, reproduced_prop.failed_data
  ensure
    Rantly.seed = nil
  end
end

# TODO: Determine type of tests required here.

# check we generate the right kind of data.
## doesn't check for distribution
class RantlyTest::Generator < Minitest::Test
  def setup
    Rantly.gen.reset
  end
end

# TODO: check that distributions of different methods look roughly correct.
class RantlyTest::Distribution < Minitest::Test
end
