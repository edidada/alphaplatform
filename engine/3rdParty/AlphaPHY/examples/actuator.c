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
///     clang alphaphy-ffi/examples/actuator.c -o target/release/actuator.exe -Ltarget/release
///     -lalphaphy_ffi.dll.lib
///     ./target/release/actuator.exe assets/actuators/actuator_mixture.xml
/// ```

void check_result_code(ResultCode code)
{
    if (code != Ok)
    {
        fprintf(stderr, "Error: operation failed with code %d\n", code);
    }
}

int main(int argc, char *argv[])
{
    if (argc < 2)
    {
        fprintf(stderr, "Usage: %s <model_file>\n", argv[0]);
        return 1;
    }

    AlphaPHYFfiResult *result = malloc(sizeof(AlphaPHYFfiResult));
    const AlphaPHYModel *model = alphaphy_load_model(argv[1], result);
    if (!model)
    {
        fprintf(stderr, "Failed to load scene model:  %s\n", result->err_msg);
        return EXIT_FAILURE;
    }
    AlphaPHYInstance *instance = alphaphy_new_instance(model);

    size_t num_actuators = alphaphy_get_num_actuators(model);
    printf("Model has %zu actuators\n", num_actuators);

    if (num_actuators > 0)
    {
        size_t actuator_index = 0;
        ResultCode rc = alphaphy_get_actuator_index(model, "a2", &actuator_index);
        check_result_code(rc);
        printf("actuator_index: %zu\n", actuator_index);

        Real value = 0.0f;
        rc = alphaphy_get_actuator_value(model, instance, actuator_index, &value);
        check_result_code(rc);
        printf("actuator[%zu] value: %.2f\n", actuator_index, value);

        // set actuator value
        rc = alphaphy_set_actuator_value(model, instance, actuator_index, 0.5f);
        check_result_code(rc);

        // step
        for (int i = 0; i < 100; ++i)
        {
            alphaphy_step(model, instance);
        }

        // get updated actuator value
        Real updated_value = 0.0f;
        rc = alphaphy_get_actuator_value(model, instance, actuator_index, &updated_value);
        check_result_code(rc);
        printf("actuator[%zu] updated value: %.2f\n", actuator_index, updated_value);
    }

    if (num_actuators > 1)
    {
        Real values[] = {0.1, 0.2};
        size_t count = num_actuators < 2 ? num_actuators : 2;

        // set multiple actuator values
        ResultCode rc = alphaphy_set_actuator_values(model, instance, values, count, 0);
        check_result_code(rc);

        printf("set multiple actuator values:\n");
        for (size_t i = 0; i < count; i++)
        {
            Real value = 0.0f;
            rc = alphaphy_get_actuator_value(model, instance, i, &value);
            if (rc != Ok)
            {
                fprintf(stderr, "Failed to get actuator[%zu] value, error code: %d\n", i, rc);
                continue;
            }
            printf("  actuator[%zu] value: %.2f\n", i, value);
        }
    }

    alphaphy_free_instance(instance);
    alphaphy_free_model((AlphaPHYModel *)model);
    free(result);

    return 0;
}