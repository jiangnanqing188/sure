# AI instrumentation as subscribers to one set of events (usage rows and the debug log).
module Ai::Instrumentation
  module_function

  # The subscribers for AI events, returned so the caller can unsubscribe them when code
  # reloads (config/initializers/ai_instrumentation.rb).
  def subscribe!
    usage = UsageSubscriber.new
    [
      ActiveSupport::Notifications.subscribe("usage.ruby_llm", usage),
      ActiveSupport::Notifications.subscribe("request.ruby_llm", usage),
      ActiveSupport::Notifications.subscribe(/\.ai\z/, usage),
      ActiveSupport::Notifications.subscribe(/\.ai\z/, DebugLogSubscriber.new)
    ]
  end
end
