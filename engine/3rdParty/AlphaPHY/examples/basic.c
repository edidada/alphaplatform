// Confidential Information of AlphaPHY. Not for disclosure or distribution without AlphaPHY's prior
// written consent.
//
// This software contains code, techniques and know-how which is confidential and proprietary to
// AlphaPHY.
//
// Product and Trade Secret source code contains trade secrets of AlphaPHY.
//
// Copyright (C) 2020-2024 AlphaPHY Technology Co., Ltd. All Rights Reserved.
//
// This software belongs to the Intellectual Property of AlphaPHY. Use of this software is subject to
// the terms and conditions in the license file accompanying. You may not use this software except
// in compliance with the license file.

#include <stdio.h>
#include <stdlib.h>
#include "../include/alphaphy_ffi.h"

/// ```bash
///     cargo build --release --package alphaphy-ffi
///     clang alphaphy-ffi/examples/basic.c -o target/release/basic.exe -Ltarget/release
///     -lalphaphy_ffi.dll.lib
///     ./target/release/basic.exe
/// ```
int main()
{
    printf("Start.\n");

    // load model
    const char *model_path = "assets/urdf/a1/urdf/a1.urdf";
    AlphaPHYFfiResult *result = malloc(sizeof(AlphaPHYFfiResult));
    result->code = Ok;
    result->err_msg = malloc(1000);
    result->err_msg_size = 1000;
    const AlphaPHYModel *model = alphaphy_load_model(model_path, result);
    if (!model)
    {
        fprintf(stderr, "Failed to load scene model:  %s\n", result->err_msg);
        return EXIT_FAILURE;
    }
    printf("Model loaded.\n");

    // create instance
    struct AlphaPHYInstance *instance = alphaphy_new_instance(model);
    printf("Instance data created.\n");

    // run step loop
    for (int i = 0; i < 10; ++i)
    {
        alphaphy_step(model, instance);
    }
    printf("Step completed.\n");

    // get link transforms
    const size_t model_links_len = alphaphy_get_num_links(model);
    struct AlphaPHYIsometry3 *link_transforms = malloc(model_links_len * sizeof(struct AlphaPHYIsometry3));
    alphaphy_get_link_poses(model, instance, link_transforms);
    for (size_t i = 0; i < model_links_len; ++i)
    {
        const struct AlphaPHYIsometry3 *transform = &link_transforms[i];
        printf("Translation: (%f, %f, %f), Rotation: (%f, %f, %f, %f)\n", transform->translation[0],
               transform->translation[1], transform->translation[2], transform->rotation[0], transform->rotation[1],
               transform->rotation[2], transform->rotation[3]);
    }

    // get contact info
    const size_t num_contacts = alphaphy_get_num_contacts(instance, model);
    struct AlphaPHYContact *contacts = malloc(num_contacts * sizeof(struct AlphaPHYContact));
    alphaphy_get_contact_info(instance, model, contacts);
    for (size_t i = 0; i < num_contacts; ++i)
    {
        const struct AlphaPHYContact *contact = &contacts[i];
        printf("Contact between geom %zu and geom %zu\n", contact->geom_a, contact->geom_b);
    }

    // Clean up
    alphaphy_free_instance(instance);
    alphaphy_free_model((AlphaPHYModel *)model);
    free(link_transforms);
    free(contacts);
    free(result->err_msg);
    free(result);
    printf("Exit.\n");
    return EXIT_SUCCESS;
}
// clang-format -i -Werror alphaphy-ffi/examples/basic.c