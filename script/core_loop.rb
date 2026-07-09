# frozen_string_literal: true

# Runs the complete Railtracks loop against the local database:
#
#   1. load and validate the demo declaration,
#   2. build the retention plan for one subject,
#   3. apply the plan and store the receipt in one transaction,
#   4. prove the personal value is gone while the rest of the row survived.
#
# Run it with:
#
#   bin/rails runner script/core_loop.rb
#
# A fresh subject is used on every run. The default secret exists so the script
# runs without setup; pass RAILTRACKS_SECRET to use your own.

require "json"
require "securerandom"

secret = ENV.fetch("RAILTRACKS_SECRET", "railtracks-local-demo-secret")
registry = Railtracks::Registry.from_yaml(Rails.root.join("config/erasure.demo.yml"))
subject_ref = "demo-#{SecureRandom.hex(8)}"
original_email = "person-#{SecureRandom.hex(4)}@example.test"
original_name = "Example Person"

user = User.create!(email: original_email, name: original_name, subject_ref: subject_ref)

def print_section(title)
  puts
  puts title
  puts "-" * title.length
end

print_section("Declaration")
registry.plan(subject: subject_ref).each do |entry|
  puts "#{entry[:model]}.#{entry[:column]}  category=#{entry[:category]}  action=#{entry[:action]}  retention=#{entry[:retention]}"
end

print_section("Plan")
plan = registry.plan(subject: subject_ref, as_of: Time.now.utc)
plan.each do |entry|
  puts "#{entry[:model]}.#{entry[:column]} => #{entry[:action]} (due #{entry[:due_at]})"
end
puts "Plan frozen: #{plan.frozen? && plan.all?(&:frozen?)}"

print_section("Subject row before erasure")
before = user.attributes.slice("id", "email", "name", "created_at", "updated_at", "subject_ref")
puts JSON.pretty_generate(before)

execution = Railtracks::ErasureExecution.new(
  registry: registry,
  model_classes: [ User ],
  secret: secret
)
store = Railtracks::ReceiptStore.new(secret: secret)
receipt = Railtracks::RecordedErasureExecution.new(execution: execution, store: store).call(
  subject_ref,
  idempotency_key: "demo-#{SecureRandom.hex(8)}"
)

print_section("Evidence record")
evidence = receipt.as_json.slice(
  "id", "subject_token", "model", "schema_fingerprint", "idempotency_key",
  "actions", "completed_at", "fingerprint", "signature"
)
puts JSON.pretty_generate(evidence)

print_section("Subject row after erasure")
user.reload
after = user.attributes.slice("id", "email", "name", "created_at", "updated_at", "subject_ref")
puts JSON.pretty_generate(after)

print_section("Verification")
checks = {
  "original email absent from the row" => !after.values.include?(original_email),
  "original name absent from the row" => !after.values.include?(original_name),
  "original email absent from the table" => User.where(email: original_email).none?,
  "original name absent from the table" => User.where(name: original_name).none?,
  "row id preserved" => before["id"] == after["id"],
  "created_at preserved" => before["created_at"] == after["created_at"],
  "retained columns unchanged" => before.slice("created_at", "updated_at") == after.slice("created_at", "updated_at"),
  "receipt verifies against the secret" => receipt.verified?(secret),
  "receipt is still stored" => Railtracks::ErasureReceipt.exists?(receipt.id),
  "evidence row count" => Railtracks::ErasureReceipt.count
}
checks.each { |name, result| puts format("%-42s %s", name, result) }

failed = checks.reject { |name, result| name == "evidence row count" || result }
raise "core loop verification failed: #{failed.keys.join(', ')}" if failed.any?

puts
puts "Core loop verified."
