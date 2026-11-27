module ApplicationCable
  class Connection < ActionCable::Connection::Base
    rescue_from StandardError, with: :report_error

    private
      def report_error(e)
        Rails.logger.error("ActionCable connection error: #{e.class}: #{e.message}")
      end
  end
end
