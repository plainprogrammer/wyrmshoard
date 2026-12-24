# What several entries have in common: for MTG, one card across all its printings.
class Catalog::Identity < ApplicationRecord
  has_many :entries, class_name: "Catalog::Entry", foreign_key: :catalog_identity_id,
    inverse_of: :identity, dependent: :restrict_with_exception

  validates :collectible_type, :external_key, :name, :content_digest, presence: true
  validates :external_key, uniqueness: { scope: :collectible_type }

  # Whether a collector can put this card on their wish list in any printing (spec 110 decision 4): its collectible type
  # has a vocabulary and a source, and it has a searchable printing. Costs one query for a registered type, none otherwise.
  #
  # @return [Boolean]
  def wishable? = Catalog.collecting.key?(collectible_type) && Catalog.sources.key?(collectible_type) && entries.searchable.exists?

  def to_param = external_key
end
