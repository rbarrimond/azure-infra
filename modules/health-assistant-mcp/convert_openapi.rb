#!/usr/bin/env ruby

require "json"
require "yaml"

document = YAML.load(JSON.parse(STDIN.read).fetch("content"))

normalize = lambda do |node|
  case node
  when Hash
    types = node["type"]
    if types.is_a?(Array) && types.include?("null")
      node["type"] = (types - ["null"]).first
      node["nullable"] = true
    end
    node.each_value { |value| normalize.call(value) }
  when Array
    node.each { |value| normalize.call(value) }
  end
end

document["openapi"] = "3.0.3"
normalize.call(document)

puts JSON.generate("content" => YAML.dump(document))
