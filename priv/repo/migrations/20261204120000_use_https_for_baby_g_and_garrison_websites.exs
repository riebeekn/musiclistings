defmodule MusicListings.Repo.Migrations.UseHttpsForBabyGAndGarrisonWebsites do
  use Ecto.Migration

  # Both sites now serve an empty page over http; only https returns content.
  def up do
    execute """
      UPDATE venues SET website = 'https://thebabyg.com'
      WHERE parser_module_name = 'BabyGParser'
    """

    execute """
      UPDATE venues SET website = 'https://www.garrisontoronto.com'
      WHERE parser_module_name = 'GarrisonParser'
    """
  end

  def down do
    execute """
      UPDATE venues SET website = 'http://thebabyg.com'
      WHERE parser_module_name = 'BabyGParser'
    """

    execute """
      UPDATE venues SET website = 'http://www.garrisontoronto.com'
      WHERE parser_module_name = 'GarrisonParser'
    """
  end
end
