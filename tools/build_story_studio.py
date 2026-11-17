# Builds studio/story.html from the template, the default lines and the menu.
import json, pathlib
root = pathlib.Path(__file__).resolve().parent.parent
story = json.loads((root/"data/story.json").read_text())
recipes = [r["name"] for r in json.loads((root/"data/catalog.json").read_text())["recipes"]]
html = (root/"studio/story_template.html").read_text()
html = html.replace("__STORY__", json.dumps(story, ensure_ascii=False)).replace("__RECIPES__", json.dumps(recipes, ensure_ascii=False))
(root/"studio/story.html").write_text(html)
print("wrote studio/story.html", len(html))
