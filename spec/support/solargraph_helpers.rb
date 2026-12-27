# frozen_string_literal: true

module SolargraphHelpers
  def load_string(filename, str)
    source = parse_string(filename, str)
    source_map = Solargraph::SourceMap.new(source)
    workspace = Solargraph::Workspace.new('.')
    bench = Solargraph::Bench.new(source_maps: [source_map], workspace: workspace)
    api_map.catalog(bench) # api_map should be defined in the spec
    source
  end

  # Util method to parse (but NOT load) a string
  # This method is mostly here for heredocs
  #
  # @param filename [String]
  # @param str [String] The source code
  #
  # @return [Solargraph::Source]
  def parse_string(filename, str)
    Solargraph::Source.load_string(str, filename)
  end

  def load_sources(*sources)
    source_maps = sources.map { |s| Solargraph::SourceMap.map(s) }
    bench = Solargraph::Bench.new(source_maps: source_maps)
    api_map.catalog bench # api_map should be defined in the spec
  end

  def assert_public_instance_method(map, query, return_type)
    pin = find_pin(query, map)
    expect(pin).to_not be_nil, "Method #{query} not found"
    expect(pin.scope).to eq(:instance)
    expect(pin.return_type.to_s).to eq(return_type.join(', '))

    yield pin if block_given?
  end

  # return_type may be one accepted inferred-type string, or several -
  # lets a spec pass against both a Solargraph release and a checkout
  # with a not-yet-released literal-inference improvement, without
  # requiring the improvement to be merged first.
  def assert_public_instance_method_inferred_type(map, query, return_type)
    pin = find_pin(query, map)
    expect(pin).to_not be_nil, "Method #{query} not found"
    expect(pin.scope).to eq(:instance)
    inferred_return_type = pin.probe(api_map).simplify_literals.to_s

    expect(Array(return_type)).to include(inferred_return_type)

    yield pin if block_given?
  end

  def assert_class_method(map, query, return_type)
    pin = find_pin(query, map)
    expect(pin).to_not be_nil
    expect(pin.scope).to eq(:class)
    expect(pin.return_type.to_s).to eq(return_type.join(', '))

    yield pin if block_given?
  end

  def assert_namespace(map, query)
    pin = find_pin(query, map)
    expect(pin).to_not be_nil
    expect(pin.scope).to eq(:class)
    expect(pin.return_type.to_s).to eq("Class<#{query}>")

    yield pin if block_given?
  end

  def find_pin(path, map = api_map)
    find_pins(path, map).first
  end

  def find_pins(path, map = api_map)
    map.pins.select { |p| p.path == path }
  end

  # @param filename [String]
  # @param position [Array(Integer, Integer)] - [line, column]
  # @return [Array<Solargraph::Pin::Base>]
  def completion_pins_at(filename, position, map = api_map)
    # @type [Solargraph::SourceMap::Clip]
    clip = map.clip_at(filename, position)
    cursor = clip.send(:cursor)
    word = cursor.chain.links.first.word

    # puts "Completion: word=#{word}, links=#{cursor.chain.links}"
    Solargraph.logger.debug(
      "Complete: word=#{word}, links=#{cursor.chain.links}"
    )

    clip.complete.pins
  end

  def completion_at(filename, position, map = api_map)
    completion_pins_at(filename, position, map).map(&:name)
  end

  def defintion_pins_at(filename, position, map = api_map)
    # @type [Solargraph::SourceMap::Clip]
    clip = map.clip_at(filename, position)
    cursor = clip.send(:cursor)
    word = cursor.chain.links.first.word

    # puts "Definition: word=#{word}, links=#{cursor.chain.links}"
    Solargraph.logger.debug(
      "Definition: word=#{word}, links=#{cursor.chain.links}"
    )

    clip.define
  end

  # @param filename [String]
  # @param position [Array(Integer, Integer)] - [line, column]
  # @param map [Solargraph::ApiMap]
  # @return [Solargraph::Pin::Base, nil]
  def definition_at(filename, position, map = api_map)
    clip = map.clip_at(filename, position)
    cursor = clip.send(:cursor)
    word = cursor.chain.links.first.word

    Solargraph.logger.debug(
      "Complete: word=#{word}, links=#{cursor.chain.links}"
    )

    clip.define.map(&:path)
  end

  # Expect that a local can be inferred with +expected_type+
  #
  # @param var_name [String]
  # @param expected_type [String]
  # @param file [String] The filename (defaults to filename defined in test)
  # @param map [Solargraph::ApiMap] The Api Map (defaults to the one defined in a test)
  #
  # @return [Solargraph::Pin::BaseVariable] The variable pin
  def expect_local_variable_type(var_name, expected_type, file = filename, map = api_map)
    var_pin = map.source_map(file).locals.find { |p| p.name == var_name }
    expect(var_pin).not_to be_nil
    expect(var_pin.probe(map).to_s).to eql(expected_type)

    var_pin
  end
end
