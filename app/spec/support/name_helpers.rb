# Names stored before the rule for names (spec 148), for specs of what such a name may still do.
module NameHelpers
  # Writes +name+ to the record's row as it is, in SQL: `update_column` and `update_all` send a value through the model's
  # `normalizes`, so they would store it trimmed, which is not what an older release stored.
  #
  # @param record [User, Household] a saved record
  # @param name [String] the name to store
  # @return [User, Household] the record, read again
  def store_name(record, name)
    record.class.lease_connection.update(record.class.sanitize_sql([ "UPDATE #{record.class.quoted_table_name} SET name = ? WHERE id = ?", name, record.id ]))
    record.reload
  end
end

RSpec.configure do |config|
  %i[model request].each { |type| config.include NameHelpers, type: }
end
