// Apply a per-block chroma weight to a 4:4:4 JPEG without re-encoding its pixels.
#include <stdio.h>
#include <jpeglib.h>

int main(int argc, char **argv)
{
    if (argc != 4) {
        fprintf(stderr, "Usage: %s input.jpg block-weights.bin output.jpg\n", argv[0]);
        return 1;
    }
    FILE *input = fopen(argv[1], "rb");
    FILE *weights = fopen(argv[2], "rb");
    FILE *output = fopen(argv[3], "wb");
    if (!input || !weights || !output) {
        perror("Open grade files");
        return 1;
    }

    struct jpeg_error_mgr input_errors, output_errors;
    struct jpeg_decompress_struct source;
    struct jpeg_compress_struct target;
    source.err = jpeg_std_error(&input_errors);
    jpeg_create_decompress(&source);
    jpeg_stdio_src(&source, input);
    jpeg_read_header(&source, TRUE);
    if (source.jpeg_color_space != JCS_YCbCr ||
        source.max_h_samp_factor != 1 || source.max_v_samp_factor != 1) {
        fprintf(stderr, "Expected a 4:4:4 YCbCr JPEG\n");
        return 1;
    }

    jvirt_barray_ptr *blocks = jpeg_read_coefficients(&source);
    // DC shifts of -32 and +6 give Cb -4 and Cr +0.75 at full weight.
    const int dc_steps[] = {-32, 6};
    for (int component = 1; component <= 2; ++component) {
        const jpeg_component_info *info = &source.comp_info[component];
        const int quantizer = source.quant_tbl_ptrs[info->quant_tbl_no]->quantval[0];
        const int denominator = 255 * quantizer;
        rewind(weights);
        for (JDIMENSION y = 0; y < info->height_in_blocks; ++y) {
            JBLOCKARRAY row = (*source.mem->access_virt_barray)(
                (j_common_ptr)&source, blocks[component], y, 1, TRUE);
            for (JDIMENSION x = 0; x < info->width_in_blocks; ++x) {
                const int weight = fgetc(weights);
                if (weight == EOF) {
                    fprintf(stderr, "Truncated block weights\n");
                    return 1;
                }
                int delta = dc_steps[component - 1] * weight;
                delta += delta < 0 ? -denominator / 2 : denominator / 2;
                row[0][x][0] += delta / denominator;
            }
        }
    }

    target.err = jpeg_std_error(&output_errors);
    jpeg_create_compress(&target);
    jpeg_stdio_dest(&target, output);
    jpeg_copy_critical_parameters(&source, &target);
    target.optimize_coding = TRUE;
    jpeg_write_coefficients(&target, blocks);
    jpeg_finish_compress(&target);
    jpeg_finish_decompress(&source);
    jpeg_destroy_compress(&target);
    jpeg_destroy_decompress(&source);
    fclose(input);
    fclose(weights);
    return fclose(output) == EOF;
}
