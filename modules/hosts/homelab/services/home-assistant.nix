{inputs, ...}: {
  flake.modules.nixos."hosts/homelab" = {
    config,
    pkgs,
    ...
  }: let
    configDir = config.services.home-assistant.configDir;
    froniusModbus = pkgs.buildHomeAssistantComponent {
      owner = "callifo";
      domain = "fronius_modbus";
      version = "1.5.0b2";
      src = inputs.fronius-modbus-src;
      dependencies = with pkgs.home-assistant.python3Packages; [
        modbus-connection
        tmodbus
      ];
    };
  in {
    services.home-assistant = {
      customComponents = [
        froniusModbus
      ];
      extraComponents = [
        "analytics"
        "apple_tv"
        "backup"
        "forecast_solar"
        "fronius"
        "go2rtc"
        "google_translate"
        "mobile_app"
        "modbus"
        "playstation_network"
        "shopping_list"
        "sun"
        "template"
        "utility_meter"
        "xbox"
        "yamaha_musiccast"
      ];

      config = {
        frontend.themes = "!include_dir_merge_named themes";

        "automation manual" = [
          {
            id = "1795582906369";
            alias = "YouTube Shorts Detection";
            description = "";
            triggers = [
              {
                trigger = "media_player.started_playing";
                target.entity_id = [
                  "media_player.living_room_lounge_tv"
                  "media_player.tv_room_tv_room"
                ];
                options = {
                  behavior = "each";
                  for = "00:00:02";
                };
              }
            ];
            conditions = [
              {
                condition = "template";
                value_template = ''
                  {% set entity = trigger.entity_id %}
                  {% set source = state_attr(entity, 'source') or state_attr(entity, 'app_name') %}
                  {% set duration = state_attr(entity, 'media_duration') | float(0) %}
                  {{ source == 'YouTube' and duration > 0 and duration <= 121 }}
                '';
              }
            ];
            actions = [
              {
                action = "remote.send_command";
                target.entity_id = "{{ trigger.entity_id | replace('media_player.', 'remote.') }}";
                data.command = "menu";
              }
            ];
            mode = "single";
          }
        ];
      };
    };

    systemd.tmpfiles.rules = [
      "d ${configDir}/themes 0750 hass hass -"
    ];
  };
}
