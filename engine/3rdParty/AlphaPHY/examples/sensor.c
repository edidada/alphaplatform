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
///     clang alphaphy-ffi/examples/sensor.c -o target/release/sensor.exe -Ltarget/release
///     -lalphaphy_ffi.dll.lib
///     ./target/release/sensor.exe assets/sensors/pendulum_sensors.xml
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

    // run step loop
    for (int i = 0; i < 100; ++i)
    {
        alphaphy_step(model, instance);
    }
    printf("Step completed.\n");

    size_t num_sensors = alphaphy_get_num_sensors(model);
    printf("Model has %zu sensors\n", num_sensors);

    if (num_sensors > 0)
    {
        // get sensor index
        size_t sensor_index = 0;
        ResultCode rc = alphaphy_get_sensor_index(model, "bodypos", &sensor_index);
        check_result_code(rc);
        printf("sensor_index: %zu\n", sensor_index);

        // get sensor values
        const Real *sensor_values = NULL;
        rc = alphaphy_get_sensor_value(model, instance, sensor_index, &sensor_values);
        check_result_code(rc);

        // get sensor dimension
        size_t dim = 0;
        rc = alphaphy_get_sensor_dim(model, instance, sensor_index, &dim);
        check_result_code(rc);

        printf("sensor dim: %zu\n", dim);
        printf("sensor[%zu] values: ", sensor_index);
        for (size_t i = 0; i < dim; i++)
        {
            printf("%.2f ", sensor_values[i]);
        }
        printf("\n");
    }

    alphaphy_free_instance(instance);
    alphaphy_free_model((AlphaPHYModel *)model);
    free(result);

    return 0;
}
