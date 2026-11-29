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

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "../include/alphaphy_ffi.h"

///```bash
///    cargo build --release --package alphaphy-ffi
///     clang alphaphy-ffi/examples/joint.c -o target/release/joint.exe
///     -Ltarget/release -lalphaphy_ffi.dll.lib
///    ./target/release/joint.exe assets/joints/ball.xml
/// ```

#ifndef M_PI
#define M_PI 3.14159265358979323846
#endif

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

    char err_msg_buffer[1024] = {0};
    AlphaPHYFfiResult result = {
        .code = Ok,
        .err_msg = err_msg_buffer,
        .err_msg_size = sizeof(err_msg_buffer),
    };
    const AlphaPHYModel *model = alphaphy_load_model(argv[1], &result);
    if (!model)
    {
        fprintf(stderr, "Failed to load scene model:  %s\n", result.err_msg ? result.err_msg : "Unknown error");
        return EXIT_FAILURE;
    }
    AlphaPHYInstance *instance = alphaphy_new_instance(model);

    // run step loop
    for (int i = 0; i < 10; ++i)
    {
        alphaphy_step(model, instance);
    }
    printf("Step completed.\n");

    size_t num_joints = alphaphy_get_num_joints(model);
    printf("Model has %zu joints\n", num_joints);
    printf("-----------------------------------------------------\n");

    // Get all joint DOF positions and velocities
    printf("Getting all joint DOF positions and velocities...\n");

    // First, calculate the total number of DOF positions and velocities
    size_t num_dof_pos = 0;
    size_t num_dof_vel = 0;

    for (size_t i = 0; i < num_joints; i++)
    {
        size_t dof_pos = 0;
        ResultCode rc = alphaphy_get_joint_num_dof_pos(model, i, &dof_pos);
        if (rc != Ok)
        {
            fprintf(stderr, "Failed to get joint %zu DOF pos count, error code: %d\n", i, rc);
            continue;
        }
        num_dof_pos += dof_pos;

        size_t dof_vel = 0;
        rc = alphaphy_get_joint_num_dof_vel(model, i, &dof_vel);
        if (rc != Ok)
        {
            fprintf(stderr, "Failed to get joint %zu DOF vel count, error code: %d\n", i, rc);
            continue;
        }
        num_dof_vel += dof_vel;
    }
    printf("num_dof_pos: %zu, alphaphy_get_num_dof_positions(instance): %zu\n", num_dof_pos,
           alphaphy_get_num_dof_positions(instance));
    printf("num_dof_vel: %zu, alphaphy_get_num_dof_velocities(instance): %zu\n", num_dof_vel,
           alphaphy_get_num_dof_velocities(instance));
    printf("-----------------------------------------------------\n");

    // get all dof positions and velocities
    const Real *all_positions = NULL;
    const Real *all_velocities = NULL;

    ResultCode rc = alphaphy_get_dof_positions(instance, &all_positions);
    check_result_code(rc);

    rc = alphaphy_get_dof_velocities(instance, &all_velocities);
    check_result_code(rc);

    if (all_positions && num_dof_pos > 0)
    {
        printf("All DOF positions: ");
        for (size_t i = 0; i < num_dof_pos && i < 10; i++)
        { // Show only first 10 values
            printf("%.4f ", all_positions[i]);
        }
        if (num_dof_pos > 10)
        {
            printf("... (showing first 10 of %zu values)", num_dof_pos);
        }
        printf("\n");
    }

    if (all_velocities && num_dof_vel > 0)
    {
        printf("All DOF velocities: ");
        for (size_t i = 0; i < num_dof_vel && i < 10; i++)
        { // Show only first 10 values
            printf("%.4f ", all_velocities[i]);
        }
        if (num_dof_vel > 10)
        {
            printf("... (showing first 10 of %zu values)", num_dof_vel);
        }
        printf("\n");
    }

    printf("-----------------------------------------------------\n");

    if (num_joints > 0)
    {
        // Get joint index by name
        const char *joint_id = "ball_joint";
        printf("Getting joint index by name : %s\n", joint_id);
        size_t joint_index = 0;
        rc = alphaphy_get_joint_index(model, joint_id, &joint_index);
        check_result_code(rc);

        size_t dof_pos_count = 0;
        rc = alphaphy_get_joint_num_dof_pos(model, joint_index, &dof_pos_count);
        check_result_code(rc);

        size_t dof_vel_count = 0;
        rc = alphaphy_get_joint_num_dof_vel(model, joint_index, &dof_vel_count);
        check_result_code(rc);

        printf("Joint index: %zu\n", joint_index);
        printf("DOF position count: %zu\n", dof_pos_count);
        printf("DOF velocity count: %zu\n", dof_vel_count);
        printf("-----------------------------------------------------\n");

        // get joint position values
        printf("Getting joint position values by index...\n");
        const Real *positions = NULL;
        rc = alphaphy_get_joint_dof_pos(model, instance, joint_index, &positions);
        check_result_code(rc);

        if (positions && dof_pos_count > 0)
        {
            printf("Joint positions (%zu values): ", dof_pos_count);
            for (size_t i = 0; i < dof_pos_count; i++)
            {
                printf("%.4f ", positions[i]);
            }
            printf("\n");

            // set new position values - need to copy internal data for modification
            printf("Setting new joint position values...\n");
            Real *new_positions = (Real *)malloc(dof_pos_count * sizeof(Real));
            if (new_positions)
            {
                if (dof_pos_count == 4)
                {
                    // q = [ sin(θ/2), 0, 0 , cos(θ/2)]
                    double angle_rad = M_PI / 2.0;
                    new_positions[0] = sin(angle_rad / 2.0); // x
                    new_positions[1] = 0.0;                  // y
                    new_positions[2] = 0.0;                  // z
                    new_positions[3] = cos(angle_rad / 2.0); // w

                    printf("Setting quaternion for 45-degree rotation around X-axis: [%.4f, %.4f, %.4f, %.4f]\n",
                           new_positions[0], new_positions[1], new_positions[2], new_positions[3]);
                }
                else
                {
                    new_positions[0] = 0.5;
                }
                rc = alphaphy_set_joint_dof_pos(model, instance, joint_index, new_positions);
                check_result_code(rc);
                free(new_positions);
            }

            // run step loop
            for (int i = 0; i < 10; ++i)
            {
                alphaphy_step(model, instance);
            }

            // get updated position values
            positions = NULL;
            rc = alphaphy_get_joint_dof_pos(model, instance, joint_index, &positions);
            check_result_code(rc);

            if (positions && dof_pos_count > 0)
            {
                printf("Updated joint positions (%zu values): ", dof_pos_count);
                for (size_t i = 0; i < dof_pos_count; i++)
                {
                    printf("%.4f ", positions[i]);
                }
                printf("\n");
            }
        }
        printf("-----------------------------------------------------\n");

        // get dof velocity values
        printf("Getting joint velocity values by index...\n");
        const Real *velocities = NULL;
        rc = alphaphy_get_joint_dof_vel(model, instance, joint_index, &velocities);
        check_result_code(rc);

        if (velocities && dof_vel_count > 0)
        {
            printf("Joint velocities (%zu values): ", dof_vel_count);
            for (size_t i = 0; i < dof_vel_count; i++)
            {
                printf("%.4f ", velocities[i]);
            }
            printf("\n");

            // set new velocity values - need to copy internal data for modification
            printf("Setting new joint velocity values...\n");
            Real *new_velocities = (Real *)malloc(dof_vel_count * sizeof(Real));
            if (new_velocities)
            {
                new_velocities[0] = 0.5;
                for (size_t i = 1; i < dof_vel_count; i++)
                {
                    new_velocities[i] = 0.0;
                }

                rc = alphaphy_set_joint_dof_vel(model, instance, joint_index, new_velocities);
                check_result_code(rc);
                free(new_velocities);
            }

            // run step loop
            for (int i = 0; i < 10; ++i)
            {
                alphaphy_step(model, instance);
            }

            // get updated velocity values
            velocities = NULL;
            rc = alphaphy_get_joint_dof_vel(model, instance, joint_index, &velocities);
            check_result_code(rc);

            if (velocities && dof_vel_count > 0)
            {
                printf("Updated joint velocities (%zu values): ", dof_vel_count);
                for (size_t i = 0; i < dof_vel_count; i++)
                {
                    printf("%.4f ", velocities[i]);
                }
                printf("\n");
            }
        }
    }
    else
    {
        printf("No joints found in the model\n");
    }

    printf("-----------------------------------------------------\n");

    // Clean up
    printf("Cleaning up...\n");
    alphaphy_free_instance(instance);
    alphaphy_free_model((AlphaPHYModel *)model);
    printf("Done!\n");
    return 0;
}
