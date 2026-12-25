# The switch between a user's own collection and the household's (spec 123 decision 5). Its page posts a kind, never an
# account. The household page's refusal to join posts here already; the choice is not written yet.
class WorkingCollectionsController < ApplicationController
  acts_on_no_collection # its kind is where the switch goes, not what a page was drawn for (spec 123 decision 7)

  def create
  end
end
