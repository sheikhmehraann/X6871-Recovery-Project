#include <string>

#define _REALLY_INCLUDE_SYS__SYSTEM_PROPERTIES_H_
#include <sys/_system_properties.h>

using std::string;

void property_override(const string &prop, const string &value)
{
    auto pi = const_cast<prop_info *>(__system_property_find(prop.c_str()));

    if (pi != nullptr)
        __system_property_update(pi, value.c_str(), value.size());
    else
        __system_property_add(prop.c_str(), prop.size(), value.c_str(), value.size());
}

void vendor_load_properties()
{
    const string prop_partitions[] = {
        "",
        "bootimage.",
        "odm.",
        "odm_dlkm.",
        "product.",
        "system.",
        "system_dlkm.",
        "system_ext.",
        "vendor.",
        "vendor_dlkm.",
    };

    for (const string &part : prop_partitions)
    {
        property_override("ro.product." + part + "brand", "Infinix");
        property_override("ro.product." + part + "manufacturer", "INFINIX");
        property_override("ro.product." + part + "model", "Infinix X6871");
        property_override("ro.product." + part + "marketname", "Infinix GT 20 Pro");
        property_override("ro.product." + part + "device", "Infinix-X6871");
        property_override("ro.product." + part + "name", "X6871-OP");
    }

    property_override("ro.product.board", "Infinix-X6871");
    property_override("ro.build.product", "Infinix-X6871");
    property_override("ro.build.characteristics", "phone");
    property_override("ro.sf.lcd_density", "480");
    property_override("ro.product.first_api_level", "34");
    property_override("ro.board.first_api_level", "31");
    property_override("ro.board.api_level", "31");
    property_override("ro.vendor.api_level", "31");
    property_override("ro.orangefox.device_model", "Infinix GT 20 Pro");
    property_override("ro.aera.device_model", "Infinix GT 20 Pro");
}
