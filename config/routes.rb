# frozen_string_literal: true

SoraeManager::Engine.routes.draw do
  get "/" => "manager#index"
  get "/giai-dau" => "manager#index"
  get "/list" => "manager#index", defaults: { format: :json }
  get "/ponds/:id" => "manager#show", defaults: { format: :json }, constraints: { id: /\d+/ }
  post "/default-pond" => "manager#set_default_pond", defaults: { format: :json }
  get "/ponds/:id/images/:image_id" => "manager#private_image", constraints: { id: /\d+/, image_id: /\d+/ }
  get "/ponds/:id/seats/:seat/history" => "manager#seat_history", defaults: { format: :json }, constraints: { id: /\d+/, seat: /\d+/ }
  post "/ponds" => "manager#create_pond", defaults: { format: :json }
  delete "/ponds/:id" => "manager#delete_empty_pond", defaults: { format: :json }, constraints: { id: /\d+/ }
  get "/ponds/:id/billing" => "manager#billing", defaults: { format: :json }, constraints: { id: /\d+/ }
  get "/ponds/:id/billing/:visit_id" => "manager#billing_detail", defaults: { format: :json }, constraints: { id: /\d+/, visit_id: /\d+/ }
  get "/ponds/:id/visits/:visit_id/history" => "manager#visit_history", defaults: { format: :json }, constraints: { id: /\d+/, visit_id: /\d+/ }
  get "/ponds/:id/reward-options" => "manager#reward_options", defaults: { format: :json }, constraints: { id: /\d+/ }
  get "/ponds/:id/inventory" => "manager#inventory", defaults: { format: :json }, constraints: { id: /\d+/ }
  get "/ponds/:id/catch-log" => "manager#catch_log", defaults: { format: :json }, constraints: { id: /\d+/ }
  get "/ponds/:id/fish-history" => "manager#fish_history", defaults: { format: :json }, constraints: { id: /\d+/ }
  get "/ponds/:id/business" => "manager#business", defaults: { format: :json }, constraints: { id: /\d+/ }
  post "/ponds/:id/activate" => "manager#activate", defaults: { format: :json }, constraints: { id: /\d+/ }
  post "/ponds/:id/lifecycle" => "manager#lifecycle", defaults: { format: :json }, constraints: { id: /\d+/ }
  post "/ponds/:id/command" => "manager#command", defaults: { format: :json }, constraints: { id: /\d+/ }
  get "/ponds/:id/customers/:customer_id/history" => "manager#customer_history", defaults: { format: :json }, constraints: { id: /\d+/, customer_id: /\d+/ }
  get "/ponds/:id/finance" => "manager#finance", defaults: { format: :json }, constraints: { id: /\d+/ }
  get "/ponds/:id/report" => "manager#report", defaults: { format: :json }, constraints: { id: /\d+/ }
end

Discourse::Application.routes.append do
  mount ::SoraeManager::Engine, at: "/quan-ly-ho-cau"
end
