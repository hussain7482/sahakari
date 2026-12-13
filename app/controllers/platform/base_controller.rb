module Platform
  class BaseController < ApplicationController
    private
      def authenticatable_class = PlatformAdmin
  end
end
