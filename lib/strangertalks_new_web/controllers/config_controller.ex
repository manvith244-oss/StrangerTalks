defmodule StrangertalksNewWeb.ConfigController do
  use StrangertalksNewWeb, :controller

  alias StrangertalksNew.AppConfig

  @doc """
  Serves non-secret UI settings (mood tags, filler lines, feature switches)
  so editing `AppConfig` updates both backend and frontend automatically.
  """
  def show(conn, _params) do
    json(conn, AppConfig.public_settings())
  end
end
