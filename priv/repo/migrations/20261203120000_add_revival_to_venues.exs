defmodule MusicListings.Repo.Migrations.AddRevivalToVenues do
  use Ecto.Migration

  def up do
    execute("""
    INSERT INTO venues(name, parser_module_name, pull_events, street, city, province, country, postal_code, website, google_map_url)
    VALUES('Revival', 'RevivalParser', true, '783 College St', 'Toronto', 'Ontario', 'Canada', 'M6G 1C5', 'https://www.revivaleventvenue.ca/', 'https://www.google.com/maps/embed?pb=!1m18!1m12!1m3!1d2886.681532316094!2d-79.4199823!3d43.6547938!2m3!1f0!2f0!3f0!3m2!1i1024!2i768!4f13.1!3m3!1m2!1s0x882b34f72beb99bf%3A0xc813c957f54edbaf!2sRevival%20Event%20Venue!5e0!3m2!1sen!2sca!4v1796352883365!5m2!1sen!2sca')
    ON CONFLICT (name) DO NOTHING
    """)
  end

  def down do
    execute("""
    DELETE FROM venues WHERE name = 'Revival'
    """)
  end
end
