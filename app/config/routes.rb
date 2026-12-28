Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions and every
  # configured database can be opened and written to, otherwise 500.
  # Used by the Docker Compose healthcheck and the Kamal proxy to verify that the app is live.
  get "up" => "health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  resource :session, only: %i[new create destroy]
  resource :registration, only: %i[new create]
  resource :password_reset, only: %i[new create edit update] # spec 126: ask for a link, set a new password
  resource :email_confirmation, only: %i[show create edit update] # spec 175: 404 unless confirmation is on
  resource :collection, only: :show do
    scope module: :collections do
      resource :selection, only: %i[create update]
      resource :export, only: :show, format: false
      resource :import_preview, only: %i[new create]
      resource :import, only: :create
      resource :condition_change, only: %i[new create]
      resource :move, only: %i[new create]
      # Spec 140: the selection moved between the member's own collection and the household's; `direction` names the kind.
      resource :crossing, only: %i[new create]
      resources :bulk_removals, only: %i[new create] do
        resource :undo, only: :create, module: :bulk_removals
      end

      # Number entry (spec 026): add cards from a set by collector number.
      resource :number_entry, only: :show do
        scope module: :number_entries do
          resources :lines, only: :create do
            resource :undo, only: :create, module: :lines
          end
          resource :ending, only: :create
        end
      end
    end
  end
  resource :more, only: :show

  # The switch between a user's own collection and the household's (spec 123 decision 5): it posts the kind, never an id.
  resource :working_collection, only: :create

  # The household (specs 120, 122, 130, 143): its page, its name, the manager's invitation code and the two steps each of
  # joining, leaving, removing a member, making one a manager and stopping being one. No path names a household or a
  # membership: all are the signed-in user's own. A removal and a promotion alone name a member, by a user's id looked up in that household
  # (spec 122, superseding spec 120 decision 11 in part; spec 130 decision 2).
  resource :household, only: %i[show edit update] do
    scope module: :households do
      resource :invitation, only: %i[create destroy]
      resource :join_confirmation, only: %i[create show] # show: Back and reload ask for the confirmation with a GET
      resource :membership, only: %i[create destroy] do
        resource :removal, only: :new, module: :memberships # spec 122: the confirmation, or the only manager's refusal
        # spec 130: a manager stops being one; new is the confirmation, or the only manager's refusal
        resource :demotion, only: %i[new create], module: :memberships
      end
      resources :members, only: :destroy do # spec 122: a manager removes a member
        resource :removal, only: :new, module: :members
        resource :promotion, only: %i[new create], module: :members # spec 130: a manager makes a member a manager
      end
    end
  end

  # The wish list (spec 110): the list, editing a wish and removing one.
  resources :wishes, path: "wishlist", only: %i[index edit update destroy] do
    resource :removal, only: :new, module: :wishes
    resource :acquisition, only: %i[new create], module: :wishes # spec 117: Got it
  end
  # Spec 117: the Undo of a Got it, named by its record, outside the wishes block since the wish may be gone.
  scope "wishlist", as: :wish, module: :wishes do
    resources :acquisitions, only: [] do
      resource :undo, only: :create, module: :acquisitions
    end
  end
  resource :licences, only: :show # spec 087: the third-party licences, for everyone
  resource :currency, only: %i[edit update] # spec 038: the signed-in account's currency

  # Locations (spec 029): the named places a collector keeps part of their collection.
  resources :locations, only: %i[index create edit update destroy] do
    resource :removal, only: :new, module: :locations
    resource :selection, only: :create, module: :locations # spec 059: the refusal page's shortcut into bulk mode
  end

  # Decks (spec 062): a deck is a location with zones; the id in every deck URL is the deck's location id (decision 4).
  resources :decks, only: %i[index show new create edit update destroy] do
    resource :removal, only: :new, module: :decks
    resource :format, only: %i[edit update], module: :decks # spec 064: change a deck's format
    resource :selection, only: :create, module: :decks # spec 067: the refusal page's shortcut into bulk mode
    resource :check, only: :show, module: :decks # spec 079: Check deck, the deck page with its checks
    resource :build, only: %i[show destroy], module: :decks # spec 173: build mode, and Done
    # Spec 141: a whole deck moved between the member's own collection and the household's; `direction` names the kind.
    resource :crossing, only: %i[new create], module: :decks
    # Spec 068: a proxy is named by its own id under its deck (the deck's location id is :deck_id).
    scope module: :decks do
      resources :proxies, only: %i[edit update destroy] do
        resource :removal, only: :new, module: :proxies
        resource :replacement, only: %i[new create], module: :proxies # spec 070: Use my copy
        resource :copy, only: %i[new create], module: :proxies # spec 070: Add a new copy
        resource :borrowing, only: %i[new create], module: :proxies # spec 142: Use a household copy
      end
    end
  end

  # Spec 068: add a proxy to a zone, named by its key in the path (:deck_id is the deck's location id, never a zone's).
  get "decks/:deck_id/zones/:zone/proxies/new", to: "decks/proxies#new", as: :new_deck_zone_proxy
  post "decks/:deck_id/zones/:zone/proxies", to: "decks/proxies#create", as: :deck_zone_proxies

  # Spec 142: return the copies borrowed for one printing in a zone.
  get "decks/:deck_id/zones/:zone/returns/new", to: "decks/returns#new", as: :new_deck_zone_return
  post "decks/:deck_id/zones/:zone/returns", to: "decks/returns#create", as: :deck_zone_returns

  # Spec 173: what build mode writes under a deck. Outside the decks block, where a scope would take the wrong prefix.
  scope "decks/:deck_id/build", module: "decks/build", as: :deck_build do
    resource :cuts_place, only: %i[show update]
    resource :undo, only: :create
    # A row's buttons: the zone by its key and the printing by its catalog id, not the card page's external key.
    scope "zones/:zone/cards/:entry_id", as: :card do
      resource :cut, only: :create
      resource :move, only: :create
      resource :copy, only: %i[create destroy] # one more and one fewer
    end
  end

  # The card scanner (spec 007; spec 009 adds the sitting and Other printings, and links it from the navigation).
  resource :scanner, only: :show
  namespace :scanner do
    resources :readings, only: :create
    resources :printings, only: :index
    resource :sitting, only: :update do # update chooses its place (spec 040)
      resources :entries, only: :create, module: :sittings do
        resource :undo, only: :create, module: :entries
      end
      resource :ending, only: %i[new create], module: :sittings
    end

    # Development-only measurement mode (spec 007 Story 5); every action answers 404 when it's off.
    resource :measurement, only: :show do
      scope module: :measurements do
        resources :captures, only: :create
        resource :framing, only: :update
        resources :events, only: :create
        resources :skips, only: :create
        resource :replay, only: %i[show create]
        resources :strips, only: :show, constraints: { id: /[\w.-]+/ }
        resources :photos, only: :show, constraints: { id: /[\w.-]+/ }
      end
    end
  end

  namespace :catalog do
    resources :entries, only: %i[index show], param: :external_key do
      resource :quick_add, only: :create
    end
    resources :identities, only: :show, param: :external_key
  end

  scope "catalog/entries/:entry_external_key", as: :catalog_entry do
    resources :lots, only: %i[new create]
    resources :deck_additions, only: %i[new create] # "Add to deck" (spec 071)
    resources :wish_additions, path: "wishes", only: %i[new create] # "Add to wishlist" (spec 110)
  end
  scope "catalog/identities/:identity_external_key", as: :catalog_identity do
    resources :wish_additions, path: "wishes", only: %i[new create] # the printings page's "Add to wishlist" (spec 110)
  end
  resources :lots, only: %i[edit update destroy] do
    resource :removal, only: :new, module: :lots
    resource :move, only: %i[new create], module: :lots
    # Spec 139: copies moved between the member's own collection and the household's; `direction` names the kind.
    resource :crossing, only: %i[new create], module: :lots
    # Spec 142: "Mark returned" on a borrowed lot. Named apart from `lot_return_path`, which is `CardContext`'s helper.
    resource :return, only: %i[new create], module: :lots, as: :marked_return
  end

  # The self-hosted OCR engine for the card scanner (spec 007, ADR 0001).
  get "ocr/:version/*path", to: "ocr_assets#show", as: :ocr_asset, format: false, constraints: { version: /v\d+\.\d+\.\d+/ }

  # The art index for the card scanner's art matching (spec 011 Story 4): global catalog data, public and immutable.
  get "scanner/art/:name", to: "scanner/art_indexes#show", as: :scanner_art_index, format: false,
    constraints: { name: /art-index-[a-z0-9-]+\.bin\.gz/ }

  namespace :admin do
    resources :users, except: :show do
      resource :deletion, only: :new, module: :users
      # Spec 162: the plan of the household this user is in. It exists only when hosted, asked at each request, so with the
      # mode off both paths are a 404.
      constraints(->(_request) { Hosted.on? }) do
        resource :plan, only: %i[edit update], module: :users
      end
    end
    resource :sign_up_setting, only: :update
    resources :price_refreshes, only: :index # spec 132: the price refresh log, read only

    # Catalog operations and background jobs (spec 015).
    resource :catalog, only: :show do
      resources :operation_starts, only: :create, module: :catalogs
      resources :operation_retries, only: :create, module: :catalogs
    end
    resources :jobs, only: %i[index show] do
      scope module: :jobs do
        resource :retry, only: :create
        resource :discard, only: %i[new create]
      end
    end
  end

  # Defines the root path route ("/")
  root "collections#root"
end
