# frozen_string_literal: true

module ::SoraeManager
  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace SoraeManager
  end
end
