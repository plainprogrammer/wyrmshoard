# The operator's recount of the stored counts (spec 174 AC-5.3): for counts left wrong by a write outside a request, a
# busy database, or a spell with hosted mode off.
namespace :households do
  desc "Recount every household's different printings"
  task recount: :environment do
    puts "Recounted #{Household::EntryCount.recount_all!} households."
  end
end
