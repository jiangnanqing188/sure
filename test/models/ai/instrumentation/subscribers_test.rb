require "test_helper"

class Ai::Instrumentation::SubscribersTest < ActiveSupport::TestCase
  test "subscribe! registers the usage and debug log subscribers" do
    subscriptions = Ai::Instrumentation.subscribe!

    assert_equal 4, subscriptions.size
  ensure
    Array(subscriptions).each { ActiveSupport::Notifications.unsubscribe(_1) }
  end

  test "a failed call writes a debug log entry with its route and error, never its key" do
    payload = { feature: "categorize", call_id: "c1", family_id: families(:dylan_family).id,
                endpoint: { name: "gpu", protocol: :compatible }, route: { endpoint: "gpu", model: "qwen3-8b" },
                error: "Ai::Error::Upstream", error_message: "busy", http_status: 503 }

    assert_difference -> { DebugLogEntry.where(category: "ai").count }, 1 do
      Ai::Instrumentation::DebugLogSubscriber.new.call(ActiveSupport::Notifications::Event.new("generate.ai", nil, nil, "1", payload))
      Ai::Instrumentation::DebugLogSubscriber.new.call(ActiveSupport::Notifications::Event.new("probe.ai", nil, nil, "2", payload))
      Ai::Instrumentation::DebugLogSubscriber.new.call(ActiveSupport::Notifications::Event.new("generate.ai", nil, nil, "3", payload.except(:error)))
    end

    entry = DebugLogEntry.where(category: "ai").last
    assert_equal "error", entry.level
    assert_equal "gpu", entry.provider_key
    assert_equal families(:dylan_family), entry.family
    assert_equal "Ai::Error::Upstream", entry.metadata["error_class"]
    assert_equal({ "endpoint" => "gpu", "model" => "qwen3-8b" }, entry.metadata["route"])
  end

  test "the redactor masks key shapes, authorization values and the endpoint's own key" do
    text = "key sk-proj-abcdefghijkl Bearer abc.def.ghi123 api_key=hunter22hunter custom-secret-value"

    scrubbed = Ai::Instrumentation::Redactor.scrub(text, secrets: [ "custom-secret-value" ])

    %w[sk-proj-abcdefghijkl abc.def.ghi123 hunter22hunter custom-secret-value].each { assert_not_includes scrubbed, _1 }
    assert_includes scrubbed, "Bearer [REDACTED]"
    assert_includes scrubbed, "api_key=[REDACTED]"
  end

  test "a secret that contains another of the endpoint's secrets is masked whole" do
    scrubbed = Ai::Instrumentation::Redactor.scrub("tenant tenant-opaque-123-region-eu",
                                                   secrets: [ "tenant-opaque-123", "tenant-opaque-123-region-eu" ])

    assert_equal "tenant [REDACTED]", scrubbed
  end
end
