locals {
  # Cosmos DB returns display names in locations, unlike the top-level ARM location.
  region_display_names = { for region in module.regions.regions : lower(region.name) => region.display_name }
  replicas = length(var.geo_locations) > 0 ? var.geo_locations : [{
    location          = var.location
    failover_priority = 0
    zone_redundant    = true
  }]
}
