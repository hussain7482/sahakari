Rails.application.routes.draw do
  get "up" => "rails/health#show", as: :rails_health_check

  # Society employees
  resource :session, only: %i[create destroy]
  resource :me, only: :show, controller: "me"
  resource :dashboard, only: :show
  resource :search, only: :show
  resource :password, only: :update
  resources :users, only: %i[index show create update] do
    resource :password_reset, only: :create, module: :users
  end
  resources :roles, only: :index
  resources :members, only: %i[index show create update]
  resource :settings, only: %i[show update]
  resources :ledgers, only: %i[index show create update destroy] do
    resource :statement, only: :show, module: :ledgers
  end
  resources :vouchers, only: %i[index show create] do
    resource :reversal, only: :create, module: :vouchers
  end
  resources :fixed_deposits, only: %i[index show create] do
    resource :quote, only: :show, module: :fixed_deposits
    resource :closure, only: :create, module: :fixed_deposits
  end
  resources :recurring_deposits, only: %i[index show create] do
    resource :quote, only: :show, module: :recurring_deposits
    resource :closure, only: :create, module: :recurring_deposits
    resources :collections, only: :create, module: :recurring_deposits
  end
  resources :loans, only: %i[index show create] do
    resource :quote, only: :show, module: :loans
    resources :repayments, only: :create, module: :loans
  end
  resources :loan_applications, only: %i[index show create update destroy] do
    resource :sanction, only: :create, module: :loan_applications
    resource :rejection, only: %i[create destroy], module: :loan_applications
  end
  resources :member_vouchers, only: %i[index show create update destroy] do
    collection { resource :cover, only: :show, module: :member_vouchers }
    resource :payment, only: :create, module: :member_vouchers
  end

  namespace :reports do
    resource :profit_and_loss, only: :show
    resource :balance_sheet, only: :show
  end

  # Our own team: sign in, then create and manage societies.
  namespace :platform do
    resource :session, only: %i[create destroy]
    resources :societies, only: %i[index show create update] do
      resources :admins, only: :index do
        resource :password_reset, only: :create, module: :admins
      end
    end
  end
end
