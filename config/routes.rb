Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  root "dashboard#show"
  get "rankings", to: "rankings#show", as: :rankings
  get "profile-photo", to: "profile_photos#show", as: :profile_photo
  resources :shifts, only: %i[ index create ] do
    patch :finish, on: :member
  end
  resource :session, only: %i[ new create destroy ]
  resources :brokers, path: "users", only: %i[ index new show create edit update ] do
    resource :report, only: :show, controller: "broker_reports" do
      get :download
      get :pdf
    end
    member do
      patch :deactivate
      patch :reactivate
    end
  end
  get "/brokers", to: redirect("/users"), as: :legacy_brokers
  resources :teams, only: %i[ index create ]
  get "broker-reports", to: "broker_reports#index", as: :broker_reports
  resources :developments, except: :destroy do
    resources :photos, controller: "development_photos", only: %i[ show destroy ]
  end
  resources :wiki_articles, path: "wiki", except: :destroy
  resources :wiki_uploads, only: %i[ create show ], param: :signed_id
  resources :leads, only: %i[ index show new create ] do
    resources :service_sessions, only: :create do
      member do
        patch :pause
        patch :resume
        patch :finish
      end
    end

    member do
      patch :assign
      patch :handoff
      patch :link_development
      post :first_contact
      patch :change_stage
      patch :schedule_follow_up
      post :complete_follow_up
    end
  end
end
