# Offline food photo guesses

The app bundles Google's AIY Food V1 TensorFlow Lite classifier and its
ordered 2,024-label map (`1.tflite`, `labels.txt`). The model runs entirely on
the Android device. Its output is a food-name guess; it does not detect portion
weight or predict nutrients.

The app maps supported labels to its local food catalogue, then estimates
calories, protein, carbohydrates, and fat from that entry and the portion the
user confirms. Labels without a reasonable local nutrition match fall back to
manual search. No photo or model result is sent online.

## Model and license

- Model: Google AIY Food V1, based on MobileNet V1, recognizing 2,023 food
  labels plus a background label.
- Model card and Apache 2.0 license: [Google AIY Food V1 on Kaggle](https://www.kaggle.com/models/google/aiy/tfLite/vision-classifier-food-v1/1).
- Label map: [Google-hosted AIY label map](https://www.gstatic.com/aihub/tfhub/labelmaps/aiy_food_V1_labelmap.csv).
- Full Apache 2.0 license text is included as `LICENSE-2.0.txt`.

The model card warns that its training data is skewed toward North American
foods, assumes a well-cropped dish, and is unsuitable for predicting
ingredients or nutrition. Its accuracy on this app's catalogue and Iranian
meals has not been measured. Treat both the name and the local nutrition values
as estimates, and check the candidate before adding it.

## Replacing the model

Keep `labels.txt` in the exact output order used by the model and update the
label-to-food mapping in `lib/domain/vision/tflite_food_classifier.dart` when
the model changes. Model assets and all inference must remain local. Do not
replace a failed or unknown prediction with mock suggestions.
