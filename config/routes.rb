Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # Society employees
  resource :session, only: %i[create destroy]
  resource :me, only: :show, controller: "me"
  resource :password, only: :update
  resources :users, only: %i[index show create update] do
    resource :password_reset, only: :create, module: :users
  end
  resources :roles, only: :index
  resources :members, only: %i[index show create update]

  # Our own team: sign in, then create and manage societies.
  namespace :platform do
    resource :session, only: %i[create destroy]
    resources :societies, only: %i[index show create update]
  end
end
