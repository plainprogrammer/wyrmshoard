# Confirming the address of an account made by public sign-up (spec 175): the confirm page its link opens and "Send
# again". No action exists yet, so every one of its routes is a 404.
#
# @see file:tenancy-and-accounts.md
class EmailConfirmationsController < ApplicationController
  acts_on_no_collection
end
