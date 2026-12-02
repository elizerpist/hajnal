plugins {
    id("com.android.asset-pack")
}

assetPack {
    packName.set("offline_models")
    dynamicDelivery { deliveryType.set("install-time") }
}
